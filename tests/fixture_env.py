"""Minimal OS environment for disposable installer and dispatch processes."""
import os
from pathlib import Path


def system_env():
    # Keep Windows machine paths, never inherit a user's profile, PATH or modules.
    keys = ('SYSTEMROOT', 'WINDIR', 'COMSPEC', 'PATHEXT', 'SYSTEMDRIVE', 'OS',
            'PROGRAMDATA', 'ALLUSERSPROFILE', 'PROGRAMFILES', 'PROGRAMFILES(X86)',
            'PROGRAMW6432', 'COMMONPROGRAMFILES', 'COMMONPROGRAMFILES(X86)',
            'COMMONPROGRAMW6432', 'PROCESSOR_ARCHITECTURE', 'NUMBER_OF_PROCESSORS')
    env = {k: v for k, v in os.environ.items() if k.upper() in keys}
    if os.name == 'nt':
        # Only the inbox PowerShell 5.1 modules are needed. The hosted image
        # also has a large set of unrelated modules in the default search path.
        env['PSModulePath'] = str(Path(env['SYSTEMROOT']) / 'System32/WindowsPowerShell/v1.0/Modules')
    return env
