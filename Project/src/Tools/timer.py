# Loaded before the fixed adapter by ToolCommand. Never interpolate rule text
# in a shell command or read executable code from a remote state directory.
def nt_schedule(seconds, entry, *args):
    import base64
    import json
    import secrets
    import subprocess
    import zlib

    if type(seconds) is not int or not 1 <= seconds <= 3600:
        raise RuntimeError("Invalid timer interval")
    source = base64.b64encode(zlib.compress(NTIZGIN_SOURCE)).decode('ascii')
    payload = base64.b64encode(json.dumps([entry, *args]).encode('ascii')).decode('ascii')
    code = ("import base64,json,zlib;"
            "NTIZGIN_TIMER=tuple(json.loads(base64.b64decode('" + payload + "')));"
            "NTIZGIN_SOURCE=zlib.decompress(base64.b64decode('" + source + "'));"
            "exec(NTIZGIN_SOURCE)")
    try:
        subprocess.run(['/usr/bin/systemd-run', '--quiet', '--no-ask-password',
                        '--unit=ntizgin-restore-' + secrets.token_hex(16),
                        '--on-active=' + str(seconds) + 's', '--timer-property=AccuracySec=1s',
                        '--property=Restart=on-failure', '--property=RestartSec=15s',
                        '--property=StartLimitIntervalSec=15min', '--property=StartLimitBurst=20',
                        '/usr/bin/python3', '-I', '-c', code],
                       stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=10, check=True)
    except (OSError, subprocess.SubprocessError):
        raise RuntimeError('Не удалось создать таймер systemd.') from None
