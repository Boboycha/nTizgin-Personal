"""Linux pg_hba.conf adapter. Run as root with a JSON request on stdin."""
import base64
import hashlib
import ipaddress
import json
import os
import re
import secrets
import stat
import subprocess
import sys
import tempfile
import time


class Error(Exception):
    pass


def require(ok, message="Некорректные параметры запроса."):
    if not ok:
        raise Error(message)


def port(value):
    require(isinstance(value, str) and re.fullmatch('[1-9][0-9]{0,4}', value)
            and int(value) <= 65535, "Некорректный порт PostgreSQL.")
    return value


def become_postgres():
    import pwd
    user = pwd.getpwnam('postgres')
    require(os.geteuid() == 0 and user.pw_uid != 0,
            "Для запуска требуется sudo от root.")
    os.chdir('/')
    os.umask(0o077)
    os.initgroups(user.pw_name, user.pw_gid)
    os.setgid(user.pw_gid)
    os.setuid(user.pw_uid)


def query(scope, sql):
    try:
        return subprocess.run(
            ['/usr/bin/psql', '-XAtqw', '-v', 'ON_ERROR_STOP=1',
             '-h', '/var/run/postgresql', '-U', 'postgres', '-p', scope,
             '-d', 'postgres', '-c', sql],
            env={'PATH': '/usr/bin:/bin', 'PGCLIENTENCODING': 'UTF8',
                 'PGPASSFILE': '/dev/null', 'PGCONNECT_TIMEOUT': '4'},
            stdin=subprocess.DEVNULL, stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL, timeout=15, check=True
        ).stdout.decode('utf8').rstrip('\n')
    except (OSError, subprocess.SubprocessError, UnicodeError):
        raise Error("Не удалось выполнить локальный запрос PostgreSQL.")


def locate(scope):
    actual, path = json.loads(query(scope, """
        SELECT json_build_array(current_setting('port'), current_setting('hba_file'))
    """))
    require(actual == scope and isinstance(path, str) and path.startswith('/')
            and path == os.path.realpath(path)
            and os.path.basename(path) == 'pg_hba.conf',
            "Не удалось подтвердить порт или путь pg_hba.conf.")
    info = os.stat(os.path.dirname(path))
    require(info.st_uid in (0, os.getuid()) and not info.st_mode & 0o022,
            "Небезопасные права каталога PostgreSQL.")
    return path


def validate(scope):
    require(query(scope, 'SELECT NOT EXISTS (SELECT FROM pg_catalog.pg_hba_file_rules '
                         'WHERE error IS NOT NULL)') == 't',
            "PostgreSQL обнаружил ошибки в правилах доступа.")


def reload_config(scope):
    require(query(scope, 'SELECT pg_catalog.pg_reload_conf()') == 't',
            "PostgreSQL отклонил запрос перечитывания настроек.")


LIMIT = 1024 * 1024
HIDDEN = ['#', '', '', '', '']
STALE = "Файл или порт изменился. Загрузите правила заново."


def valid(v):
    if not (isinstance(v, list) and len(v) == 5 and
            all(isinstance(x, str) for x in v)):
        return False
    kind, db, user, addr, method = v
    if (kind not in ('host', 'hostssl', 'hostnossl')
            or method not in ('scram-sha-256', 'md5', 'reject')
            or not all(re.fullmatch('[A-Za-z_][A-Za-z_0-9$-]{0,62}', x)
                       for x in (db, user))
            or (addr != 'all' and not re.fullmatch('[a-fA-F0-9.:]{1,45}/[0-9]{1,3}', addr))):
        return False
    if addr == 'all':
        return True
    try:
        net = ipaddress.ip_network(addr)
        return str(net.prefixlen) == addr.split('/')[1] and (
            net.version == 6 or str(net) == addr)
    except ValueError:
        return False


def shadows(a, b, outer, inner):
    if not (a[4] == 'reject' and a[0] in ('host', b[0])
            and (a[1] == b[1] or (a[1] == 'all' and b[1] != 'replication'))
            and a[2] in ('all', b[2])):
        return False
    if outer is None or inner is None:
        return outer is None
    return (outer.version == inner.version and inner.prefixlen >= outer.prefixlen
            and inner.network_address in outer)


MARK = b'# NTIZGIN-HBA-OFF-v1 '
OFF = re.compile(re.escape(MARK) + br'(0|[1-9][0-9]{0,10}) [0-9a-f]{32} ')
DURATIONS = (5, 30, 60)


def parse(data):
    require(len(data) <= LIMIT and b'\0' not in data and
            b'\r' not in data.replace(b'\r\n', b'') and
            not re.search(br'\\[ \t]*(?:\r?\n|\Z)', data),
            "Размер или формат файла не поддерживается. Проверьте переносы строк.")
    lines = data.splitlines(True)
    require(len(lines) <= 4096, "Слишком много строк в файле.")
    rows, rejects = [], []
    for i, line in enumerate(lines):
        marker = OFF.match(line)
        if marker:
            line = line[marker.end():]
        body = line.partition(b'#')[0].strip(b' \t\r\n')
        v = re.split('[ \t]+', body.decode('ascii', 'replace'))
        editable = valid(v)
        require(not line.startswith(MARK) and (not marker or editable),
                "Повреждена отметка отключённого правила.")
        row = dict(id=str(i+1), values=v if editable else HIDDEN, editable=editable,
                   active=not marker, minutes=0, until=int(marker[1]) if marker else 0)
        if not editable:
            if not body:
                row['comment'] = True
            row['warning'] = ("Защищённая запись." if body else
                              "Комментарий или пустая строка.")
        elif marker:
            if row['until'] and row['until'] <= time.time():
                row['warning'] = "Срок отключения истёк. Проверьте правило."
        else:
            net = None if v[3] == 'all' else ipaddress.ip_network(v[3])
            if any(shadows(a, v, outer, net) for a, outer in rejects):
                row['warning'] = "Правило перекрыто предыдущим reject."
            if v[4] == 'reject':
                rejects.append((v, net))
        rows.append(row)
    return lines, rows


def render(data, desired, timers=None):
    lines, rows = parse(data)
    require(isinstance(desired, list) and len(desired) <= 4096)
    known = {r['id']: r for r in rows}
    seen, result = set(), []
    newline = b'\r\n' if b'\r\n' in data else b'\n'
    supplied = [item.get('id') for item in desired if isinstance(item, dict)]
    require(len(supplied) == len(desired) and all(isinstance(k, str) for k in supplied))
    present = set(supplied)
    now = int(time.time())
    locked = {r['id'] for r in rows if not r['editable'] or not r['active']}
    protected = [r['id'] for r in rows if r['id'] in locked
                 and (not r.get('comment') or r['id'] in present)]
    require([k for k in supplied if k in locked] == protected,
            "Нельзя удалять или переставлять защищённые строки.")

    # A disabled rule stays between the same surviving original records.
    segment = {}
    index = 0
    for row in rows:
        segment[row['id']] = index
        if not row['active']:
            index += 1
    index = 0
    for key in supplied:
        if key in known:
            require(segment[key] == index, "Нельзя перемещать отключённое правило.")
            if not known[key]['active']:
                index += 1

    # Keep omitted comments in their original slots between protected records.
    hidden = []
    for i, row in enumerate(rows):
        if row['id'] in present:
            continue
        if row.get('comment'):
            hidden.append((i, lines[i]))
        elif b'#' in lines[i]:
            hidden.append((i, lines[i][lines[i].index(b'#'):]))
    hidden.reverse()

    boundaries = iter(int(k)-1 for k in protected)
    next_locked = next(boundaries, len(rows))
    for item in desired:
        key, v = item['id'], item.get('values')
        if key.startswith('new-{') and key.endswith('}'):
            key = 'new-' + key[5:-1]
        require(key.lower() not in seen)
        seen.add(key.lower())
        old = known.get(key)
        active, minutes = item.get('active', True), item.get('minutes', 0)
        require(type(active) is bool and type(minutes) is int and
                (minutes == 0 or (not active and minutes in DURATIONS and old and old['active'])),
                "Недопустимый срок отключения.")
        if key in locked:
            i = int(key)-1
            require(old['values'] == v, "Нельзя менять защищённую строку.")
            while hidden and hidden[-1][0] < i:
                result.append(hidden.pop()[1])
            line = lines[i]
            if old['active']:
                require(active, "Нельзя отключить защищённую строку.")
            elif active:
                line = line[OFF.match(line).end():]
            result.append(line)
            next_locked = next(boundaries, len(rows))
            continue
        while hidden and hidden[-1][0] <= len(result) and hidden[-1][0] < next_locked:
            result.append(hidden.pop()[1])
        if not active:
            require(old and old['values'] == v, "Отключать можно только исходное правило без правок.")
            until = now + minutes * 60 if minutes else 0
            line = MARK + ('%d %s ' % (until, secrets.token_hex(16))).encode('ascii') + lines[int(key)-1]
            if minutes and timers is not None:
                timers.append((minutes, OFF.match(line)[0]))
            result.append(line)
            continue
        if old:
            line = lines[int(key)-1]
            if old['values'] == v:
                result.append(line)
                continue
            body = line.partition(b'#')[0].rstrip(b' \t\r\n')
            suffix = line[len(body):]
        else:
            require(re.fullmatch(r'new-[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}', key.lower()))
            suffix = newline
        require(valid(v), "Проверьте тип, базу, роль, адрес all или сеть CIDR и метод.")
        result.append(' '.join(v).encode('ascii') + suffix)
    result.extend(line for _, line in reversed(hidden))
    return b''.join(x if x.endswith(b'\n') or i == len(result)-1 else x+newline
                    for i, x in enumerate(result))


def read_file(path):
    with os.fdopen(os.open(path, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK), 'rb') as f:
        s = os.fstat(f.fileno())
        require(stat.S_ISREG(s.st_mode) and s.st_nlink == 1 and
                s.st_uid == os.getuid() and stat.S_IMODE(s.st_mode) in (0o600, 0o640),
                "Требуется обычный файл postgres с правами 0600 или 0640.")
        attrs = os.listxattr(f.fileno())
        require(set(attrs) <= {'security.selinux'}, "Дополнительные атрибуты файла не поддерживаются.")
        label = os.getxattr(f.fileno(), 'security.selinux') if attrs else None
        data = f.read(2*LIMIT+1)
        require(len(data) <= 2*LIMIT, "Превышен размер файла.")
        return data, (s.st_uid, s.st_gid, stat.S_IMODE(s.st_mode), label)


def replace(path, data, meta):
    uid, gid, mode, label = meta
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(path), prefix='.hba-')
    try:
        with os.fdopen(fd, 'wb') as f:
            f.write(data)
            f.flush()
            os.fchown(fd, uid, gid)
            os.fchmod(fd, mode)
            if label and ('security.selinux' not in os.listxattr(fd) or
                          os.getxattr(fd, 'security.selinux') != label):
                os.setxattr(fd, 'security.selinux', label)
            os.fsync(fd)
        require(read_file(tmp) == (data, meta), "Не удалось сохранить атрибуты файла.")
        os.replace(tmp, path)
    finally:
        if os.path.exists(tmp):
            os.unlink(tmp)


def revision(scope, path, data, meta):
    return hashlib.sha256(repr((scope, path, meta)).encode() + b'\0' + data).hexdigest()


def scheduler(scope):
    # Fork before dropping privileges. Only fixed-size timer requests cross
    # this socket. The privileged child never reads HBA or receives its text.
    import socket
    client, server = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
    pid = os.fork()
    if pid == 0:
        client.close()
        try:
            while True:
                packet = server.recv(128)
                if not packet:
                    break
                if not re.fullmatch(b'(5|30|60):[0-9a-f]{64}', packet):
                    break
                minutes, digest = packet.decode('ascii').split(':')
                nt_schedule(int(minutes)*60, 'hba_enable', scope, digest)
                server.sendall(b'1')
        finally:
            os._exit(0)
    server.close()

    def arm(minutes, digest):
        client.sendall(('%d:%s' % (minutes, digest)).encode('ascii'))
        if client.recv(1) != b'1':
            raise RuntimeError()

    def close():
        client.close()
        os.waitpid(pid, 0)

    return arm, close


def enable_due(content, fingerprint, digest):
    lines, rows = parse(content)
    matches = [i for i, r in enumerate(rows) if not r['active'] and r['until']
               and fingerprint(lines[i].rstrip(b'\r\n')) == digest]
    if not matches:
        return content
    require(len(matches) == 1, "Обнаружен дубликат отключённого правила.")
    i = matches[0]
    require(rows[i]['until'] <= time.time(), "Срок отключения ещё не истёк.")
    lines[i] = lines[i][OFF.match(lines[i]).end():]
    return b''.join(lines)


def transaction(req, scope, path, directory, arm=None, timer=None):
    action = req['action']
    data, meta = read_file(path)
    rev = revision(scope, path, data, meta)
    pending = path + '.ntizgin-pending'
    state = None
    try:
        raw, backup_meta = read_file(pending)
    except FileNotFoundError:
        pass
    else:
        state = json.loads(raw.decode('ascii'))
        original = base64.b64decode(state['backup'], validate=True)
        require(backup_meta == meta and state['before'] == revision(scope, path, original, meta)
                and rev in (state['before'], state['after'], state.get('transition'))
                and re.fullmatch('[0-9a-f]{64}', state['token']),
                "Файл расходится с резервной копией. Нужна ручная проверка.")

    def response(content, message, token=None):
        out = dict(scope=scope, scopes=[scope], revision=revision(scope, path, content, meta),
                   rows=parse(content)[1], message=message)
        if token:
            out['token'] = token
        return out

    def install(expected, content):
        require(locate(scope) == path and read_file(path) == (expected, meta), STALE)
        replace(path, content, meta)
        os.fsync(directory)
        validate(scope)
        require(read_file(path) == (content, meta), STALE)
        reload_config(scope)

    def finish():
        os.replace(pending, path + '.ntizgin-backup')
        os.fsync(directory)

    def fingerprint(line):
        return revision(scope, path, line, meta)

    def save(record):
        replace(pending, json.dumps(record).encode('ascii'), meta)
        os.fsync(directory)

    timers = []
    if timer:
        candidate = enable_due(data, fingerprint, timer)
        if state:
            # Keep an outstanding UI confirmation and its rollback valid.
            # The expired marker may also exist only in the rollback copy.
            require(state.get('ready') and rev == state['after'], STALE)
            restored = enable_due(original, fingerprint, timer)
            if candidate == data and restored == original:
                return
            updated = dict(state, before=fingerprint(restored), after=fingerprint(candidate),
                           backup=base64.b64encode(restored).decode('ascii'))
            if candidate != data:
                validate(scope)
                save(dict(state, transition=updated['after']))
                try:
                    install(data, candidate)
                except Exception:
                    if read_file(path) == (candidate, meta):
                        install(candidate, data)
                    save(state)
                    raise
            save(updated)
            return
        if candidate == data:
            return
    if action == 'load' and not timer:
        if state:
            message = ("Ожидается подтверждение или откат." if state.get('ready') and rev == state['after']
                       else "Операция прервана. Выполните откат.")
            return response(data, message, state['token'])
        return response(data, "Правила загружены.")
    if not timer:
        require(req.get('revision') == rev, STALE)
    if action in ('confirm', 'rollback'):
        require(state and req.get('token') == state['token'], "Нет операции с таким токеном.")
        if action == 'rollback':
            install(data, original)
            data = original
            message = "Исходный файл восстановлен. Запрошено перечитывание."
        else:
            require(state.get('ready') and rev == state['after'], "Операция прервана. Выполните откат.")
            validate(scope)
            require(read_file(path) == (data, meta), STALE)
            message = "Изменения подтверждены."
        finish()
        return response(data, message)

    require(not state, "Сначала подтвердите изменения или выполните откат.")
    if not timer:
        candidate = render(data, req.get('rows'), timers)
    if action == 'preview':
        return response(candidate, "Предпросмотр. Файл не изменён.")
    if data == candidate:
        return response(data, "Изменений нет.")
    token = secrets.token_hex(32)
    out = response(candidate, "Запрошено перечитывание. Проверьте доступ и подтвердите изменения.", token)
    validate(scope)
    if timers:
        markers = {OFF.match(line)[0]: line for line in candidate.splitlines(True) if OFF.match(line)}
        try:
            for minutes, marker in timers:
                arm(minutes, fingerprint(markers[marker].rstrip(b'\r\n')))
        except Exception:
            raise Error("Не удалось запустить таймер. Файл не изменён.")
    record = dict(before=rev, after=out['revision'], token=token,
                  backup=base64.b64encode(data).decode('ascii'))
    save(record)
    try:
        install(data, candidate)
        record['ready'] = True
        save(record)
    except Exception:
        try:
            current = read_file(path)
            if current == (candidate, meta):
                install(candidate, data)
            else:
                require(current == (data, meta), STALE)
            finish()
        except Exception:
            raise Error("Сбой применения. Откат не подтверждён. Проверьте файл и резервную копию.")
        raise Error("Не удалось применить изменения. Исходный файл сохранён.")
    if timer:
        finish()
        return
    return out


def run(req, timer=None):
    require(isinstance(req, dict) and req.get('action') in ('load', 'preview', 'apply', 'confirm', 'rollback'))
    scope = req.get('scope', '')
    scope = port('5432' if scope == '' and req['action'] == 'load' else scope)
    if req['action'] == 'apply' and isinstance(req.get('rows'), list) and any(
            isinstance(row, dict) and row.get('minutes') for row in req['rows']):
        arm, close = scheduler(scope)
        try:
            return locked(req, scope, arm=arm)
        finally:
            close()
    return locked(req, scope, timer=timer)


def locked(req, scope, arm=None, timer=None):
    import fcntl
    become_postgres()
    path = locate(scope)
    directory = os.open(os.path.dirname(path), os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        try:
            fcntl.flock(directory, fcntl.LOCK_EX | (0 if timer else fcntl.LOCK_NB))
        except BlockingIOError:
            raise Error("Файл занят другой операцией.")
        return transaction(req, scope, path, directory, arm, timer)
    finally:
        os.close(directory)


def main():
    try:
        result = run(json.load(sys.stdin))
    except Error as exc:
        result = {'error': str(exc)}
    except Exception:
        result = {'error': 'Ошибка запроса или работы с файлом PostgreSQL.'}
    print(json.dumps(result, ensure_ascii=True))


def worker(args):
    try:
        entry, scope, digest = args
        require(entry == 'hba_enable' and re.fullmatch('[0-9a-f]{64}', digest))
        run(dict(action='load', scope=port(scope)), timer=digest)
    except Exception:
        raise SystemExit(1)


if __name__ == '__main__':
    if globals().get('NTIZGIN_TIMER') is not None:
        worker(NTIZGIN_TIMER)
    else:
        main()
