"""Disposable native LibreNMS matrix runner. No host ports or repository-root mounts."""
import argparse, hashlib, json, pathlib, secrets, subprocess, tarfile, tempfile, time, uuid

parser = argparse.ArgumentParser()
parser.add_argument('--release', required=True, choices=['26.5.1', '26.11.0'])
parser.add_argument('--package', type=pathlib.Path, required=True)
parser.add_argument('--results', type=pathlib.Path, required=True)
args = parser.parse_args()
assets = pathlib.Path(__file__).resolve().parent
args.results.mkdir(parents=True, exist_ok=True)
prefix = 'windows-agent-compat-' + uuid.uuid4().hex[:10]
network, image = prefix + '-net', prefix + '-image'
containers = [prefix + '-db', prefix + '-fixture', prefix + '-app']
db_credential = secrets.token_hex(24)
with tarfile.open(args.package) as archive:
    manifests = [m.name for m in archive.getmembers() if m.name.endswith('/manifest.txt')]
    assert len(manifests) == 1
    package_root = manifests[0].rsplit('/', 1)[0]
    assert package_root.startswith('librenms-windows-agent-overlay-') and '/' not in package_root

def docker(*values, input=None, check=True):
    result = subprocess.run(['docker', *values], input=input, text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=600)
    with (args.results / 'commands.log').open('a') as log:
        safe_values = [value.replace(db_credential, '<generated-test-credential>') for value in values]
        log.write(json.dumps({'args': safe_values, 'exit': result.returncode}) + '\n' + result.stdout.replace(db_credential, '<generated-test-credential>') + '\n')
    if check and result.returncode:
        raise RuntimeError(result.stdout.replace(db_credential, '<generated-test-credential>')[-5000:])
    return result.stdout.replace(db_credential, '<generated-test-credential>')

def put(container, target, content):
    docker('exec', '-i', container, 'sh', '-c', 'cat > ' + target, input=content)

try:
    with tempfile.TemporaryDirectory() as work:
        build = pathlib.Path(work)
        (build / 'Dockerfile').write_text('FROM librenms/librenms:' + args.release +
            '\nUSER root\nRUN apk add --no-cache sudo net-snmp && mkdir -p /usr/local/sbin\nENTRYPOINT ["tail"]\nCMD ["-f","/dev/null"]\n')
        docker('build', '-t', image, str(build))
    docker('network', 'create', '--internal', '--label', 'windows-agent-compat=' + prefix, network)
    docker('run', '-d', '--name', containers[0], '--network', network,
           '--label', 'windows-agent-compat=' + prefix,
           '-e', 'MARIADB_ROOT_PASSWORD=' + db_credential, '-e', 'MARIADB_DATABASE=librenms',
           '-e', 'MARIADB_USER=librenms', '-e', 'MARIADB_PASSWORD=' + db_credential, 'mariadb:10.11')
    for container in containers[1:]:
        docker('run', '-d', '--name', container, '--network', network,
               '--network-alias', 'agent-a.example.test' if container == containers[1] else 'app.example.test',
               '--network-alias', 'agent-b.example.test' if container == containers[1] else 'poller.example.test',
               '--label', 'windows-agent-compat=' + prefix, image)
    fixture, app = containers[1:]
    docker('cp', str(assets / 'native-fixture-server.py'), fixture + ':/tmp/native-fixture-server.py')
    docker('exec', '-d', fixture, 'python3', '/tmp/native-fixture-server.py')
    put(fixture, '/tmp/snmpd.conf', 'agentaddress udp:161\nrocommunity public\nsysName synthetic.example.test\nsysLocation Synthetic test\n')
    docker('exec', '-d', fixture, 'snmpd', '-f', '-Lo', '-C', '-c', '/tmp/snmpd.conf')
    for attempt in range(60):
        if 'alive' in docker('exec', containers[0], 'mariadb-admin', '-uroot', '-p' + db_credential, 'ping', check=False):
            break
        time.sleep(1)
    else:
        raise RuntimeError('Synthetic database did not become ready')
    put(app, '/opt/librenms/.env', 'APP_KEY=base64:AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA=\nDB_HOST=' + containers[0] +
        '\nDB_DATABASE=librenms\nDB_USERNAME=librenms\nDB_PASSWORD=' + db_credential + '\nCACHE_STORE=file\nCACHE_DRIVER=file\nSESSION_DRIVER=file\n')
    put(app, '/opt/librenms/config.php', "<?php\n$config['user']='librenms';\n$config['install_dir']='/opt/librenms';\n"
        "$config['rrd_dir']='/data/rrd';\n$config['log_dir']='/data/logs';\n$config['update']=false;\n$config['distributed_poller']=false;\n")
    docker('exec', app, 'sh', '-c', 'mkdir -p /data/rrd /data/logs /tmp/native-tests; chown -R librenms:librenms /data /opt/librenms/storage /opt/librenms/bootstrap/cache')
    docker('exec', '-u', 'librenms', app, 'php', 'artisan', 'migrate', '--force')
    docker('cp', str(args.package.resolve()), app + ':/tmp/package.tar.gz')
    # Model a managed updater that stages the release under a root-only directory.
    docker('exec', app, 'sh', '-c', 'mkdir -m 0700 /tmp/package && tar xzf /tmp/package.tar.gz -C /tmp/package')
    probe = '/tmp/package/' + package_root + '/payload/windows-agent-overlay/integration-capabilities.php'
    docker('exec', '-u', 'librenms', app, 'sh', '-c', 'test ! -r "$1"', 'sh', probe)
    docker('exec', app, 'bash', '/tmp/package/' + package_root + '/install-overlay.sh', '--librenms-root', '/opt/librenms')
    # The third device exercises SNMP + UnixAgent alongside the two agent-only devices.
    docker('exec', '-u', 'librenms', app, 'php', 'lnms', 'device:add', '-f', '--v2c', '-c', 'public', '-o', 'windows', fixture)
    source = "<?php chdir('/opt/librenms');$init_modules=[];require 'includes/init.php';echo App\\Models\\Device::where('hostname','" + fixture + "')->firstOrFail()->device_id;"
    snmp_id = docker('exec', '-i', '-u', 'librenms', app, 'php', input=source).strip()
    for source in ['native-integration.php', 'fixtures/sql-server-performance-counters.json', 'fixtures/horizon-central-precedence.json', '../fixtures/agent-metadata-contract.json']:
        docker('cp', str(assets / source), app + ':/tmp/native-tests/' + pathlib.Path(source).name)
    output = docker('exec', '-u', 'librenms', '-e', 'WINDOWS_AGENT_ISOLATED_TEST=1', app, 'php',
                    '/tmp/native-tests/native-integration.php', '/opt/librenms', 'agent-a.example.test', 'agent-b.example.test', snmp_id)
    (args.results / 'native-integration.log').write_text(output)
    receipts = [json.loads(line) for line in output.splitlines() if line.startswith('{"native":')]
    assert len(receipts) == 1 and receipts[0]['passed'] >= 21 and 'Exception:' not in output
    # Reproduce the ownership metadata emitted by older overlay releases. The
    # installer must migrate active rows without restoring deliberately deleted ones.
    mark_legacy = "<?php chdir('/opt/librenms');$init_modules=[];require 'includes/init.php';$d=App\\Models\\Device::where('hostname','agent-a.example.test')->firstOrFail();$a=$d->applications()->where('app_type','windows-agent')->firstOrFail();$a->discovered=1;$a->save();echo $a->app_id;"
    legacy_id = docker('exec', '-i', '-u', 'librenms', app, 'php', input=mark_legacy).strip()
    for _ in range(2):
        docker('exec', app, '/usr/local/sbin/librenms-windows-agent-overlay-reapply')
    verify_ownership = "<?php chdir('/opt/librenms');$init_modules=[];require 'includes/init.php';$a=App\\Models\\Application::findOrFail(" + legacy_id + ");exit((int)$a->discovered===0 && App\\Models\\Application::withTrashed()->where('deleted_at','!=',null)->exists()?0:1);"
    docker('exec', '-i', '-u', 'librenms', app, 'php', input=verify_ownership)
    snapshot = "<?php chdir('/opt/librenms');$init_modules=[];require 'includes/init.php';$d=App\\Models\\Device::where('hostname','agent-a.example.test')->firstOrFail();$a=$d->applications()->where('app_type','windows-agent')->firstOrFail();echo json_encode(['app_id'=>$a->app_id,'device_id'=>$d->device_id,'horizon'=>$a->data['horizon_central_meta'],'rrds'=>glob(App\\Facades\\LibrenmsConfig::get('rrd_dir').'/'.$d->hostname.'/app-windows-agent-*.rrd')]);"
    before = json.loads(docker('exec', '-i', '-u', 'librenms', app, 'php', input=snapshot))
    with tarfile.open(args.package) as package:
        paths = package.extractfile(package_root + '/manifest.txt').read().decode().splitlines()
        paths = [p for p in paths if args.release != '26.5.1' or p != 'LibreNMS/Modules/WindowsAgent.php']
        assert all(not pathlib.PurePosixPath(p).is_absolute() and '..' not in pathlib.PurePosixPath(p).parts for p in paths)
        expected = {p: hashlib.sha256(package.extractfile(package_root + '/payload/' + p).read()).hexdigest() for p in paths}
    # A core refresh may remove additive files. Reapply must restore every byte.
    docker('exec', app, 'rm', '-f', *['/opt/librenms/' + p for p in paths])
    docker('exec', app, '/usr/local/sbin/librenms-windows-agent-overlay-reapply')
    sums = docker('exec', app, 'sha256sum', *['/opt/librenms/' + p for p in paths])
    actual = {line.split()[1].removeprefix('/opt/librenms/'): line.split()[0] for line in sums.splitlines()}
    assert actual == expected
    modules = 'unix-agent,applications,windows-agent' if args.release == '26.11.0' else 'unix-agent,applications'
    post = docker('exec', '-u', 'librenms', app, 'php', 'lnms', 'device:poll', str(before['device_id']), '-m', modules, '-vv')
    assert 'Exception:' not in post and 'Error polling' not in post and 'Windows Agent telemetry: current' in post
    after = json.loads(docker('exec', '-i', '-u', 'librenms', app, 'php', input=snapshot))
    assert before == after, 'Reapply changed application, Horizon ownership or RRD identity'
    docker('exec', app, 'bash', '/tmp/package/' + package_root + '/rollback-overlay.sh', '--librenms-root', '/opt/librenms')
    rolled_back = json.loads(docker('exec', '-i', '-u', 'librenms', app, 'php', input=snapshot))
    assert before == rolled_back, 'Rollback changed application, Horizon data or RRD identity'
    if args.release == '26.11.0':
        disabled = "<?php chdir('/opt/librenms');$init_modules=[];require 'includes/init.php';exit(App\\Facades\\LibrenmsConfig::get('poller_modules.windows-agent')?1:0);"
        docker('exec', '-i', '-u', 'librenms', app, 'php', input=disabled)
    (args.results / 'result.json').write_text(json.dumps({'release': args.release, 'native': receipts[0], 'package_install_reapply': 'passed'}, indent=2))
    print('PASS native LibreNMS ' + args.release + ': ' + str(receipts[0]['passed']) + ' checks')
finally:
    # Names are generated here, never selected from an inventory or caller input.
    docker('stop', *containers, check=False)
    docker('rm', '-v', *containers, check=False)
    docker('network', 'rm', network, check=False)
