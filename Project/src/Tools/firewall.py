"""Root-only firewalld rich rule adapter. Python 3.6+, also usable via -c."""
import fcntl
import hashlib
import ipaddress
import json
import os
import re
import secrets
import subprocess
import sys
import tempfile
import time

ROOT = '/run/ntizgin-firewall'
PERMANENT = '/var/lib/ntizgin-firewall'


def private_dir(path):
    os.makedirs(path, mode=0o700, exist_ok=True)
    st = os.lstat(path)
    if st.st_uid or st.st_mode != 0o40700:
        raise RuntimeError()


def lock(wait=False):
    private_dir(ROOT)
    fd = open(ROOT + '/lock', 'a')
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | (0 if wait else fcntl.LOCK_NB))
        return fd
    except Exception:
        fd.close()
        raise


def run(*args):
    return subprocess.check_output(args, stdin=subprocess.DEVNULL,
                                   stderr=subprocess.DEVNULL, timeout=8,
                                   env={'PATH': '/usr/sbin:/usr/bin', 'LC_ALL': 'C'}).decode()


def firewall(scope, option):
    zone, layer = scope.split('/')
    args = ['--permanent'] if layer == 'permanent' else []
    return run('/usr/bin/firewall-cmd', '--zone=' + zone, *args, option)


def rules(scope):
    lines = firewall(scope, '--list-rich-rules').rstrip('\n').split('\n')
    if lines == ['']:
        return set()
    if len(set(lines)) != len(lines) or any(
            not line.startswith('rule ') or line.count('"') % 2 or '\r' in line
            for line in lines):
        raise RuntimeError()
    return set(lines)


def change(scope, add, remove, deadline=None):
    for op, items in [('add', add), ('remove', remove)]:
        for item in sorted(items):
            if deadline and time.monotonic() >= deadline:
                raise RuntimeError()
            firewall(scope, '--' + op + '-rich-rule=' + item)


def pending(scope):
    root = ROOT if scope.endswith('/runtime') else PERMANENT
    private_dir(root)
    return root + '/' + scope.replace('/', '.') + '.json'


def read_job(path):
    try:
        with open(path) as f:
            return json.load(f)
    except FileNotFoundError:
        return None


def inactive(scope):
    data = read_job(pending(scope) + '.off')
    if data is None:
        return {}
    require(isinstance(data, dict))
    for raw, meta in data.items():
        require(row(raw)['editable'] and type(meta['until']) is int
                and meta['until'] >= 0 and re.fullmatch('[a-f0-9]{32}', meta['id']))
    return data


def store(path, data):
    with tempfile.NamedTemporaryFile(dir=os.path.dirname(path), mode='w', delete=False) as f:
        json.dump(data, f, sort_keys=True)
        f.flush()
        os.fsync(f.fileno())
    os.replace(f.name, path)


def restore(job):
    scope = job['scope']
    current = rules(scope)
    old, new = set(job['before']), set(job['after'])
    # Never replace the whole zone. Repeated recovery is idempotent.
    change(scope, old - new - current, (new - old) & current)
    actual = rules(scope)
    if (actual ^ old) & (old ^ new):
        raise RuntimeError()
    if 'off_before' in job:
        store(pending(scope) + '.off', job['off_before'])
    os.unlink(pending(scope))
    return actual


ZONE = re.compile(r'[A-Za-z0-9_][A-Za-z0-9_.-]{0,63}')
NEW = re.compile(r'new-(?:\{[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\}|'
                 r'[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12})', re.I)
RICH = re.compile(r'rule family="ipv4" source address="([0-9./]+)" '
                  r'port port="([0-9]+)" protocol="(tcp|udp)" (accept|drop|reject)')


class Error(Exception):
    pass


def require(ok, message='Некорректные данные запроса.'):
    if not ok:
        raise Error(message)


def digest(value):
    return hashlib.sha256(json.dumps(value, ensure_ascii=True).encode()).hexdigest()


def render(values):
    require(isinstance(values, list) and len(values) == 4 and
            all(isinstance(v, str) for v in values))
    source, port, proto, action = values
    try:
        network = ipaddress.IPv4Network(source)
    except ValueError:
        raise Error('Укажите корректную сеть IPv4 в формате CIDR.')
    require(str(network) == source and re.fullmatch(r'[1-9][0-9]{0,4}', port)
            and int(port) <= 65535 and proto in ('tcp', 'udp')
            and action in ('accept', 'drop', 'reject'),
            'Проверьте CIDR, порт, протокол и действие.')
    return ('rule family="ipv4" source address="{}" port port="{}" '
            'protocol="{}" {}').format(*values)


def row(raw):
    result = dict(id=digest(raw), values=[raw, '', '', ''], editable=False, active=True, until=0,
                  warning='Доступно только для чтения.')
    match = RICH.fullmatch(raw)
    if match:
        values = list(match.groups())
        if '/' not in values[0]:
            values[0] += '/32'
        try:
            render(values)
            return dict(id=result['id'], values=values, editable=True, active=True, until=0)
        except Error:
            pass
    return result


def canonical(raw):
    parsed = row(raw)
    return render(parsed['values']) if parsed['editable'] else raw


def desired(current, off, rows):
    require(isinstance(rows, list))
    original = {digest(raw): raw for raw in current | set(off)}
    seen, result, unique, disabled = set(), set(), set(), {}
    for item in rows:
        require(isinstance(item, dict))
        key, values = item.get('id'), item.get('values')
        active, minutes = item.get('active', True), item.get('minutes', 0)
        require(type(active) is bool and type(minutes) is int and minutes in (0, 5, 30, 60))
        require(isinstance(key, str) and key not in seen)
        seen.add(key)
        raw = original.get(key)
        require(raw is not None or NEW.fullmatch(key))
        require(not minutes or (not active and raw in current))
        if raw in off or not active:
            require(raw is not None and row(raw)['editable'] and values == row(raw)['values'],
                    'Переключать можно только существующее правило без изменения полей.')
        elif raw is None or values != row(raw)['values']:
            require(raw is None or row(raw)['editable'], 'Правило защищено от изменения.')
            raw = render(values)
        normalized = canonical(raw)
        require(normalized not in unique, 'Правило повторяется.')
        unique.add(normalized)
        if active:
            result.add(raw)
        elif raw in off:
            disabled[raw] = off[raw]
        else:
            disabled[raw] = dict(id=secrets.token_hex(16),
                                 until=int(time.time()) + minutes * 60 if minutes else 0)
    for key in original.keys() - seen:
        require(original[key] not in off and row(original[key])['editable'],
                'Правило защищено от удаления.')
    return result, disabled


def schedule(seconds, entry, scope, key):
    try:
        nt_schedule(seconds, entry, scope, key)
    except Exception:
        raise Error('Не удалось запустить таймер. Правила не изменены.')


def timer(entry, scope, key):
    zone, layer = scope.split('/')
    require(ZONE.fullmatch(zone) and layer in ('runtime', 'permanent'))
    require(re.fullmatch('[a-f0-9]{32}', key))
    while True:
        with lock(True):
            path = pending(scope)
            job = read_job(path)
            if entry == 'rollback':
                if job and job['id'] == key:
                    restore(job)
                return
            require(entry == 'enable')
            # An earlier disable may be restored by a pending SSH rollback.
            # Let confirmation finish without holding the lock while waiting.
            if job and not any(m['id'] == key for name in ('off_before', 'off_after')
                               for m in job.get(name, {}).values()):
                return
            if job and (layer == 'permanent' or time.monotonic() >= job['expires']):
                restore(job)
                job = None
            if not job:
                off = inactive(scope)
                raw = next((r for r, m in off.items() if m['id'] == key and m['until']), None)
                if raw is None:
                    return
                current = rules(scope)
                if raw not in current:
                    require(canonical(raw) not in {canonical(r) for r in current},
                            'Конфликт с действующим правилом.')
                    change(scope, {raw}, set())
                    require(raw in rules(scope))
                del off[raw]
                store(path + '.off', off)
                return
        time.sleep(2)


def available(layer):
    args = ['--permanent'] if layer == 'permanent' else []
    return [z + '/' + layer for z in run('/usr/bin/firewall-cmd', *args,
                                         '--get-zones').split() if ZONE.fullmatch(z)]


def revision(scope, current, off):
    return digest([scope, sorted(current), sorted((r, m['id'], m['until']) for r, m in off.items())])


def handle(req):
    require(isinstance(req, dict))
    action, scope = req.get('action'), req.get('scope', '')
    require(action in ('load', 'apply', 'confirm', 'rollback'))
    scopes = sorted(available('runtime') + available('permanent'))
    if action == 'load' and scope == '':
        scope = run('/usr/bin/firewall-cmd', '--get-default-zone').strip() + '/runtime'
    require(scope in scopes, 'Зона недоступна.')
    current = rules(scope)
    path = pending(scope)
    job = read_job(path)
    runtime = scope.endswith('/runtime')

    off = inactive(scope)
    # A rule already restored outside the adapter must not be re-added later.
    if not job and off:
        live = {canonical(raw) for raw in current}
        remaining = {raw: meta for raw, meta in off.items() if canonical(raw) not in live}
        if remaining != off:
            off = remaining
            store(path + '.off', off)

    def response(message, data=current):
        saved = inactive(scope)
        rows = []
        for raw in sorted(data | set(saved)):
            item = row(raw)
            if raw in saved and raw not in data:
                item.update(active=False, until=saved[raw]['until'])
                if item['until'] and item['until'] <= time.time():
                    item['warning'] = 'Срок истёк. Проверьте таймер или включите правило вручную.'
            rows.append(item)
        return dict(scope=scope, scopes=scopes, revision=revision(scope, data, saved),
                    rows=rows, message=message)

    if action == 'load':
        if job and not runtime:
            return response('Запись прервана. При применении будет выполнен только откат.')
        return response('Ожидается подтверждение или откат.' if job else 'Правила загружены.')
    if action in ('confirm', 'rollback'):
        require(runtime)
        token = req.get('token')
        require(job and isinstance(token, str) and
                secrets.compare_digest(job['token'], digest(token)),
                'Операция не найдена или токен неверен.')
        if action == 'rollback':
            return response('Изменения отменены.', restore(job))
        require(time.monotonic() < job['expires'] and current == set(job['after'])
                and off == job['off_after']
                and req.get('revision') == revision(scope, current, off),
                'Срок истёк или правила изменились. Подтверждение невозможно.')
        os.unlink(path)
        return response('Изменения подтверждены.')

    require(not (job and runtime), 'Сначала подтвердите или отмените предыдущие изменения.')
    require(req.get('revision') == revision(scope, current, off),
            'Правила изменились. Загрузите их заново.')
    target, disabled = desired(current, off, req.get('rows'))
    # With the lock held, a permanent journal means a previous writer died.
    if job:
        return response('Прерванная запись отменена. Повторите изменения.', restore(job))
    if target == current and disabled == off:
        return response('Нет изменений.')
    token = secrets.token_hex(32)
    job = dict(scope=scope, before=sorted(current), after=sorted(target),
               id=secrets.token_hex(16), token=digest(token), expires=time.monotonic() + 120)
    job.update(off_before=off, off_after=disabled)
    for raw, meta in disabled.items():
        if raw not in off and meta['until']:
            schedule(max(1, meta['until'] - int(time.time())), 'enable', scope, meta['id'])
    if runtime:
        job['expires'] = time.monotonic() + 120
        schedule(120, 'rollback', scope, job['id'])
    require(rules(scope) == current, 'Правила изменились. Повторите загрузку.')
    store(path, job)
    try:
        change(scope, target - current, current - target,
               job['expires'] - 40 if runtime else None)
        require(rules(scope) == target)
        if off != disabled:
            store(path + '.off', disabled)
        result = response('Изменения сохранены.', target)
        if runtime:
            result.update(token=token, message='Проверьте доступ по SSH и подтвердите изменения '
                          'до автоматического отката через {} с.'.format(
                              max(0, int(job['expires'] - time.monotonic()))))
        else:
            os.unlink(path)
        return result
    except Exception:
        try:
            restore(job)
        except Exception:
            raise Error('Откат не завершён. Требуется проверка на сервере.')
        raise Error('Применение не удалось. Изменения отменены.')


def main():
    try:
        request = json.load(sys.stdin)
        with lock():
            result = handle(request)
    except Error as exc:
        result = {'error': str(exc)}
    except BlockingIOError:
        result = {'error': 'Идёт другая операция. Повторите позже.'}
    except Exception:
        result = {'error': 'Не удалось выполнить операцию. Проверьте запрос и службы сервера.'}
    print(json.dumps(result, ensure_ascii=True))


if globals().get('NTIZGIN_TIMER'):
    for attempt in range(3):
        try:
            timer(*NTIZGIN_TIMER)
            break
        except Exception:
            if attempt == 2:
                raise SystemExit(1)
            time.sleep(3)
elif __name__ == '__main__':
    main()
