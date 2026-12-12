import sys, subprocess, os
r = subprocess.run([sys.executable, '-I', 'tools/build.py', sys.argv[1],
                    '--against', sys.argv[2], '--from', sys.argv[3], '--to', sys.argv[4]],
                   capture_output=True, text=True)
sys.stdout.write('  %-10s $%s-$%s  %s' % (os.path.basename(os.path.dirname(sys.argv[1])),
                 sys.argv[3], sys.argv[4], 'OK\n' if r.returncode == 0 else 'FAILED\n'))
if r.returncode:
    sys.stdout.write(r.stdout + r.stderr)
sys.exit(r.returncode)
