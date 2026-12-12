<?php

declare(strict_types=1);

use WindowsAgentOverlay\Horizon\ApiSession;
use WindowsAgentOverlay\Horizon\CurlApiSession;
use WindowsAgentOverlay\Horizon\HorizonCollectionCoordinator;
use WindowsAgentOverlay\Horizon\HorizonCoordination;
use WindowsAgentOverlay\Horizon\HorizonFailure;
use WindowsAgentOverlay\Horizon\HorizonPodDiscovery;
use WindowsAgentOverlay\Horizon\HorizonTriggerProducer;
use WindowsAgentOverlay\Horizon\PodCollector;

require_once dirname(__DIR__, 2) . '/librenms-overlay/tools/horizon-central-lib.php';
require_once dirname(__DIR__, 2) . '/librenms-overlay/tools/horizon-central-collector.php';
require_once dirname(__DIR__, 2) . '/librenms-overlay/tools/horizon-central-config.php';

final class FakeHorizonSession implements ApiSession
{
    /** @param array<string,array<mixed>|HorizonFailure> $responses */
    public function __construct(private readonly array $responses)
    {
    }

    public function get(string $path): array
    {
        $response = $this->responses[$path] ?? new HorizonFailure('fixture_missing');
        if ($response instanceof HorizonFailure) throw $response;

        return $response;
    }

    public function close(): void
    {
    }
}

final class FakeHorizonCoordination implements HorizonCoordination
{
    /** @var array<int,array{site:string,display_device:string,device_id:int}> */
    public array $registrations = [];
    /** @var list<string> */
    public array $pending = [];
    /** @var array<string,string> */
    public array $locks = [];
    /** @var array<string,bool> */
    public array $cooldowns = [];
    public bool $failReads = false;

    public function register(array $registration): void
    {
        $this->registrations[$registration['device_id']] = $registration;
    }

    public function unregister(string $site, int $deviceId, string $hostname): void
    {
        unset($this->registrations[$deviceId]);
    }

    public function registrationForDevice(int $deviceId, string $hostname): ?array
    {
        if ($this->failReads) throw new RuntimeException('redis unavailable');

        return $this->registrations[$deviceId] ?? null;
    }

    public function emit(string $site): bool
    {
        if (in_array($site, $this->pending, true)) return false;
        $this->pending[] = $site;

        return true;
    }

    public function consume(): ?string
    {
        return array_shift($this->pending);
    }

    public function acquire(string $site, int $ttlSeconds): ?string
    {
        if (isset($this->locks[$site])) return null;
        $this->locks[$site] = 'fixture-token';

        return 'fixture-token';
    }

    public function release(string $site, string $token): void
    {
        if (($this->locks[$site] ?? null) === $token) unset($this->locks[$site]);
    }

    public function cooldownActive(string $site): bool
    {
        return $this->cooldowns[$site] ?? false;
    }

    public function markCooldown(string $site, int $seconds): void
    {
        $this->cooldowns[$site] = true;
    }
}

function expect(bool $condition, string $message): void
{
    if (! $condition) throw new RuntimeException($message);
}

/** @return array<string,mixed> */
function testConfig(): array
{
    return [
        'site' => 'abc', 'dns_suffix' => 'example.test', 'display_device' => 'abc-vcs2.example.test',
        'enabled' => true, 'pool_warning_percent' => 50, 'pool_critical_percent' => 90,
        'pool_minimum_spares' => 2, 'machine_detail_limit' => 1000, 'machine_issue_limit' => 100, 'page_size' => 100, 'max_pages' => 2,
        'disconnected_stuck_fallback_minutes' => 240,
    ];
}

/** @return array<string,array<mixed>|HorizonFailure> */
function successfulResponses(string $identity = 'ABC Pod'): array
{
    $machines = [];
    $machines[] = ['id' => 'a1', 'name' => 'abc-desktop-001', 'desktop_pool_id' => 'pool-a', 'state' => 'AVAILABLE'];
    $machines[] = ['id' => 'a2', 'name' => 'abc-desktop-002', 'desktop_pool_id' => 'pool-a', 'state' => 'ERROR'];
    $machines[] = ['id' => 'b1', 'desktop_pool_id' => 'pool-b', 'state' => 'AVAILABLE'];
    for ($i = 2; $i <= 10; $i++) $machines[] = ['id' => 'b' . $i, 'desktop_pool_id' => 'pool-b', 'state' => 'ERROR'];

    return [
        'rest/config/v1/environment-properties' => ['local_pod_name' => $identity, 'cluster_name' => 'ABC Cluster'],
        'rest/monitor/v3/connection-servers' => [
            ['id' => 'cs1', 'name' => 'abc-vcs1', 'status' => 'OK', 'connection_count' => 3, 'details' => ['version' => '8.12'], 'services' => [['status' => 'OK']], 'cs_replications' => [['server_name' => 'abc-vcs2', 'status' => 'OK']], 'certificate' => ['valid' => true]],
            ['id' => 'cs2', 'name' => 'abc-vcs2', 'status' => 'OK', 'connection_count' => 2, 'services' => [], 'cs_replications' => [['server_name' => 'abc-vcs1', 'status' => 'OK']]],
            ['id' => 'cs3', 'name' => 'abc-vcs3', 'status' => 'OK', 'connection_count' => 0, 'services' => [], 'cs_replications' => []],
        ],
        'rest/config/v2/connection-servers' => [
            ['id' => 'cs1', 'name' => 'abc-vcs1', 'enabled' => true, 'local_connection_server' => true, 'bypass_tunnel' => true, 'bypass_pcoip_gateway' => true, 'bypass_app_blast_gateway' => true],
            ['id' => 'cs2', 'name' => 'abc-vcs2', 'enabled' => true],
            ['id' => 'cs3', 'name' => 'abc-vcs3', 'enabled' => true],
        ],
        'rest/monitor/v3/ad-domains' => [[
            'dns_name' => 'ad.example.test', 'netbios_name' => 'EXAMPLE', 'domain_type' => 'PRIMARY',
            'connection_servers' => [['name' => 'abc-vcs1', 'status' => 'FULLY_ACCESSIBLE', 'trust_relationship' => 'OK'], ['name' => 'abc-vcs2', 'status' => 'FULLY_ACCESSIBLE', 'trust_relationship' => 'OK']],
            'service_accounts' => [['status' => 'ACTIVE']],
        ]],
        'rest/monitor/v3/gateways' => [['name' => 'abc-horizon-gw', 'status' => 'OK', 'details' => ['type' => 'UAG', 'version' => '23'], 'active_connection_count' => 4]],
        'rest/inventory/v1/sessions?page=1&size=100' => [['machine_id' => 'logged-in', 'session_state' => 'CONNECTED', 'session_protocol' => 'BLAST', 'user_name' => 'must-not-persist', 'client_ip' => '192.0.2.10']],
        'rest/inventory/v1/desktop-pools' => [
            ['id' => 'pool-a', 'name' => 'Instant A', 'display_name' => 'Instant A', 'source' => 'INSTANT_CLONE', 'enabled' => true],
            ['id' => 'pool-b', 'name' => 'Instant B', 'display_name' => 'Instant B', 'source' => 'INSTANT_CLONE', 'enabled' => true],
            ['id' => 'manual', 'name' => 'Manual', 'type' => 'MANUAL', 'source' => 'VIRTUAL_CENTER', 'enabled' => true],
            ['id' => 'full-clone', 'name' => 'Full Clone', 'display_name' => 'Full Clone Desktop', 'type' => 'AUTOMATED', 'source' => 'VIRTUAL_CENTER', 'enabled' => false],
            ['id' => 'published', 'name' => 'Published Desktop', 'type' => 'RDS', 'source' => 'RDS', 'enabled' => true],
            ['id' => 'physical', 'name' => 'Physical Desktop', 'type' => 'MANUAL', 'source' => 'UNMANAGED', 'enabled' => true],
            ['id' => 'new-type', 'name' => 'New Type Desktop', 'type' => 'FUTURE_TYPE', 'source' => 'FUTURE_SOURCE'],
            ['id' => 'legacy-desktop', 'enabled' => false],
        ],
        'rest/inventory/v1/machines?page=1&size=100' => $machines,
    ];
}

$tests = [];
$tests['shared Horizon health policy fixtures'] = static function (): void {
    $path = dirname(__DIR__, 2) . '/tests/fixtures/horizon-health-policy.json';
    $fixture = json_decode((string) file_get_contents($path), true, flags: JSON_THROW_ON_ERROR);
    foreach ($fixture['connection_server_status'] as $row) {
        $result = PodCollector::classifyConnectionServerStatus($row['status'], $row['enabled']);
        expect($result['state'] === $row['state'] && $result['reason_code'] === $row['reason_code'], 'Connection Server policy fixture failed');
    }
    foreach ($fixture['api_services'] as $row) {
        $result = PodCollector::classifyApiService($row['name'], $row['status'], $row['gateway_expected']);
        expect($result['state'] === $row['state'] && $result['reason_code'] === $row['reason_code'], 'API service policy fixture failed');
    }
    foreach ($fixture['replication'] as $row) {
        $result = PodCollector::classifyReplication($row['status']);
        expect($result['state'] === $row['state'] && $result['reason_code'] === $row['reason_code'], 'replication policy fixture failed');
    }
    foreach ($fixture['domain_access'] as $row) {
        $result = PodCollector::classifyDomainAccess($row['status']);
        expect($result['state'] === $row['state'] && $result['reason_code'] === $row['reason_code'], 'domain policy fixture failed');
    }
    foreach ($fixture['service_accounts'] as $row) {
        $result = PodCollector::classifyServiceAccount($row['status']);
        expect($result['state'] === $row['state'] && $result['reason_code'] === $row['reason_code'], 'service-account policy fixture failed');
    }
    foreach ($fixture['gateways'] as $row) {
        $result = PodCollector::classifyGateway($row['status'], $row['configured']);
        expect($result['state'] === $row['state'] && $result['reason_code'] === $row['reason_code'], 'gateway policy fixture failed');
    }
    foreach ($fixture['pod_aggregation'] as $row) {
        $members = array_map(static fn (string $state): array => ['state' => $state, 'enabled' => 1], $row['states']);
        $result = PodCollector::aggregatePodHealth($members);
        expect($result['state'] === $row['expected_state'] && $result['reason_code'] === $row['reason_code'], 'pod aggregation fixture failed');
    }
};
$tests['seed priority and validation'] = static function (): void {
    $seeds = PodCollector::seedEndpoints(testConfig());
    expect($seeds === ['abc-vcs1.example.test', 'abc-vcs2.example.test'], 'seed priority changed');
    expect(PodCollector::candidateEndpoints(testConfig(), ['discovered_connection_servers' => ['abc-vcs3', 'abc-horizon-gw.other.test']]) === ['abc-vcs1.example.test', 'abc-vcs2.example.test', 'abc-vcs3.example.test'], 'discovered endpoint constraints failed');
};
$tests['failover discovery gateway exclusion and scoring'] = static function (): void {
    $attempts = [];
    $collector = new PodCollector(static function (string $endpoint) use (&$attempts): ApiSession {
        $attempts[] = $endpoint;
        if (str_contains($endpoint, 'vcs1')) throw new HorizonFailure('timeout');

        return new FakeHorizonSession(successfulResponses());
    });
    $fixtureValue = str_repeat('x', 12);
    $snapshot = $collector->collect(testConfig(), ['username' => 'reader', 'password' => $fixtureValue]);
    expect($attempts === ['abc-vcs1.example.test', 'abc-vcs2.example.test'], 'failover order incorrect');
    expect($snapshot['horizon_central_meta']['source_endpoint'] === 'abc-vcs2.example.test', 'fallback source not recorded');
    expect(in_array('abc-vcs3.example.test', $snapshot['discovered_connection_servers'], true), 'additional Connection Server not discovered');
    expect(! in_array('abc-horizon-gw.example.test', $snapshot['discovered_connection_servers'], true), 'gateway became API failover candidate');
    expect(count($snapshot['horizon_gateways']) === 1, 'gateway not displayed');
    // Both pools have only one available machine, which is below the two-spare
    // minimum, so both are critical under the capacity-first policy.
    expect($snapshot['horizon_pools'][0]['health_state'] === 'critical', 'a pool with one available machine should be critical');
    expect($snapshot['horizon_pools'][1]['health_state'] === 'critical', 'a pool with one available machine should be critical');
    expect($snapshot['horizon_pools_summary']['pools_critical'] === 2, 'critical pool total missing');
    expect($snapshot['horizon_pools_summary']['pools_total'] === 2, 'desktop inventory changed capacity rollups');
    expect($snapshot['horizon_additional_desktop_pools'] === [
        ['name' => 'Manual', 'display_name' => 'Manual', 'type' => 'MANUAL', 'source' => 'VIRTUAL_CENTER', 'enabled' => 1],
        ['name' => 'Full Clone', 'display_name' => 'Full Clone Desktop', 'type' => 'AUTOMATED', 'source' => 'VIRTUAL_CENTER', 'enabled' => 0],
        ['name' => 'Published Desktop', 'display_name' => 'Published Desktop', 'type' => 'RDS', 'source' => 'RDS', 'enabled' => 1],
        ['name' => 'Physical Desktop', 'display_name' => 'Physical Desktop', 'type' => 'MANUAL', 'source' => 'UNMANAGED', 'enabled' => 1],
        ['name' => 'New Type Desktop', 'display_name' => 'New Type Desktop', 'type' => 'FUTURE_TYPE', 'source' => 'FUTURE_SOURCE', 'enabled' => null],
        ['name' => 'legacy-desktop', 'display_name' => 'legacy-desktop', 'type' => '', 'source' => '', 'enabled' => 0],
    ], 'desktop inventory lost a pool or its reported metadata');
    $poolMetrics = \WindowsAgentOverlay\HorizonProjection::poolMetrics($snapshot);
    expect(count($poolMetrics) === 14, 'inventory-only desktop pools emitted capacity metrics');
    expect(count($snapshot['horizon_pool_machines']) === 12, 'bounded all-machine inventory was not retained');
    expect($snapshot['horizon_pool_machines'][0]['issue'] === 1, 'issue-first machine ordering changed');
    expect($snapshot['horizon_pool_machine_issues'][0]['name'] === 'abc-desktop-002', 'bounded issue-machine identity was not retained');
    expect(! str_contains(json_encode($snapshot, JSON_THROW_ON_ERROR), $fixtureValue), 'credential leaked into snapshot');
    expect(! str_contains(json_encode($snapshot, JSON_THROW_ON_ERROR), 'must-not-persist'), 'user or client identity leaked into snapshot');
    expect(($snapshot['horizon_central_meta']['requests_total'] ?? 0) >= 8, 'collector request count missing');
    expect(($snapshot['horizon_central_meta']['pages_total'] ?? 0) >= 2, 'collector page count missing');
    expect(($snapshot['horizon_central_meta']['inventory_complete'] ?? 0) === 1, 'complete inventory was not recorded');
};
$tests['desktop pool HTTP response distinguishes a valid empty list'] = static function (): void {
    $decodeResponse = new ReflectionMethod(CurlApiSession::class, 'decodeResponse');
    $poolPath = 'rest/inventory/v1/desktop-pools';
    foreach ([
        '' => 'invalid_json',
        "{ \n }" => 'invalid_response_shape',
    ] as $body => $reason) {
        try {
            $decodeResponse->invoke(null, $poolPath, $body);
            throw new RuntimeException('missing desktop pool list was accepted as empty inventory');
        } catch (HorizonFailure $failure) {
            expect($failure->reason === $reason, 'unexpected malformed pool response reason');
        }
    }
    expect($decodeResponse->invoke(null, $poolPath, '[]') === [], 'valid empty inventory was rejected');
    expect($decodeResponse->invoke(null, $poolPath, '{"items":[]}') === ['items' => []], 'existing pool response envelope changed');
    expect($decodeResponse->invoke(null, 'rest/logout', '') === [], 'empty logout response changed');
};
$tests['desktop pool read failure tries the next verified seed'] = static function (): void {
    $responses = successfulResponses();
    $firstSeed = $responses;
    $firstSeed['rest/inventory/v1/desktop-pools'] = new HorizonFailure('timeout');
    $collector = new PodCollector(static function (string $host) use ($responses, $firstSeed): ApiSession {
        return new FakeHorizonSession(str_contains($host, 'vcs1') ? $firstSeed : $responses);
    });
    $snapshot = $collector->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    expect($snapshot['horizon_central_meta']['source_endpoint'] === 'abc-vcs2.example.test', 'pool failure did not try the next seed');
    expect($snapshot['horizon_central_meta']['inventory_complete'] === 1, 'the fallback snapshot is not complete');
    expect(count($snapshot['horizon_additional_desktop_pools']) === 6, 'the fallback seed did not publish its inventory');
};
$tests['failed desktop pool inventory retains last good until a valid refresh'] = static function (): void {
    $config = testConfig();
    $credential = ['username' => 'reader', 'password' => str_repeat('x', 12)];
    $responses = successfulResponses();
    $good = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect($config, $credential);
    $good['horizon_central_meta']['last_success_utc'] = gmdate('c', time() - 60);

    foreach ([
        'timeout' => new HorizonFailure('timeout'),
        'invalid_response_shape' => ['unexpected' => true],
    ] as $reason => $invalidResponse) {
        $responses['rest/inventory/v1/desktop-pools'] = $invalidResponse;
        $collector = new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses));
        $stale = $collector->collect($config, $credential, $good);
        expect($stale['horizon_api_summary']['state'] === 'stale', 'failed inventory was presented as fresh');
        expect($stale['horizon_central_meta']['inventory_complete'] === 0, 'failed inventory was marked complete');
        expect($stale['horizon_central_meta']['last_success_utc'] === $good['horizon_central_meta']['last_success_utc'], 'failed inventory advanced last success');
        expect($stale['horizon_pools'] === $good['horizon_pools'], 'failed inventory erased clone pools');
        expect($stale['horizon_additional_desktop_pools'] === $good['horizon_additional_desktop_pools'], 'failed inventory erased additional pools');
        expect(str_contains($stale['horizon_central_meta']['reason'], 'desktop_pools_' . $reason), 'failed inventory reason lost its request identity');

        try {
            $collector->collect($config, $credential);
            throw new RuntimeException('unavailable inventory was accepted on first collection');
        } catch (HorizonFailure $failure) {
            expect(str_contains($failure->reason, 'desktop_pools_' . $reason), 'first-run pool failure was not recorded');
        }
    }

    $responses['rest/inventory/v1/desktop-pools'] = [];
    $fresh = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect($config, $credential, $good);
    expect($fresh['horizon_central_meta']['outcome'] === 'fresh', 'valid empty inventory was treated as a failed request');
    expect($fresh['horizon_pools'] === [] && $fresh['horizon_additional_desktop_pools'] === [], 'valid inventory did not remove retired pools');
};
$tests['identity mismatch retains stale last good'] = static function (): void {
    $credential = ['username' => 'reader', 'password' => str_repeat('x', 12)];
    $good = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession(successfulResponses())))->collect(testConfig(), $credential);
    $bad = new PodCollector(static fn (): ApiSession => new FakeHorizonSession(successfulResponses('Different Pod')));
    $stale = $bad->collect(testConfig(), $credential, $good);
    expect($stale['horizon_api_summary']['state'] === 'stale', 'identity mismatch did not retain stale data');
    expect($stale['horizon_api_summary']['sessions_total'] === $good['horizon_api_summary']['sessions_total'], 'last good values were overwritten');
    expect(str_contains($stale['horizon_central_meta']['reason'], 'pod_identity_mismatch'), 'sanitized mismatch reason absent');
    expect($stale['horizon_central_meta']['endpoints_attempted'] >= 2, 'failed endpoint attempts were not observed');
    expect($stale['horizon_central_meta']['inventory_complete'] === 0, 'stale refresh incorrectly retained complete inventory state');
    expect($stale['horizon_central_meta']['snapshot_inventory_complete'] === 1, 'stale refresh lost last-good snapshot coverage');
};
$tests['authentication and authorization failures are sanitized'] = static function (): void {
    $attempt = 0;
    $collector = new PodCollector(static function () use (&$attempt): ApiSession {
        $attempt++;
        throw new HorizonFailure($attempt === 1 ? 'authentication_failed' : 'authorization_failed');
    });
    try {
        $collector->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
        throw new RuntimeException('authentication failures unexpectedly succeeded');
    } catch (HorizonFailure $failure) {
        expect(str_contains($failure->reason, 'authentication_failed'), 'authentication reason missing');
        expect(str_contains($failure->reason, 'authorization_failed'), 'authorization reason missing');
        expect(! str_contains($failure->reason, str_repeat('x', 12)), 'credential leaked into failure reason');
    }
};
$tests['partial endpoint and truncation become incomplete'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/inventory/v1/sessions?page=1&size=1'] = [['machine_id' => 'x', 'session_state' => 'CONNECTED']];
    $responses['rest/inventory/v1/machines?page=1&size=1'] = [['id' => 'x', 'desktop_pool_id' => 'pool-a', 'state' => 'AVAILABLE']];
    $config = testConfig();
    $config['page_size'] = 1;
    $config['max_pages'] = 1;
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect($config, ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    expect($snapshot['horizon_api_summary']['sessions_truncated'] === 1, 'session truncation absent');
    expect($snapshot['horizon_pools_summary']['pools_incomplete'] === 2, 'truncated pool inventories should be incomplete');
};
$tests['low spare capacity is critical with faults and a warning when merely busy'] = static function (): void {
    // Capacity-first policy: fewer than two available machines with faulted/stuck
    // machines is critical (the shortage will not self-recover); fewer than two
    // available with nothing broken (fully utilised) is only a warning.
    $responses = successfulResponses();
    $responses['rest/inventory/v1/desktop-pools'] = [
        ['id' => 'zero-ready', 'name' => 'Zero Ready', 'source' => 'INSTANT_CLONE', 'enabled' => true],
        ['id' => 'no-unused', 'name' => 'No Unused', 'source' => 'LINKED_CLONE', 'enabled' => true],
    ];
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = [
        ['machine_id' => 'u1', 'session_state' => 'CONNECTED'],
        ['machine_id' => 'u2', 'session_state' => 'CONNECTED'],
    ];
    $responses['rest/inventory/v1/machines?page=1&size=100'] = [
        ['id' => 'z1', 'desktop_pool_id' => 'zero-ready', 'state' => 'ERROR'],
        ['id' => 'z2', 'desktop_pool_id' => 'zero-ready', 'state' => 'MAINTENANCE'],
        ['id' => 'u1', 'desktop_pool_id' => 'no-unused', 'state' => 'CONNECTED'],
        ['id' => 'u2', 'desktop_pool_id' => 'no-unused', 'state' => 'CONNECTED'],
    ];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $zeroReady = $snapshot['horizon_pools'][0];
    $fullyUsed = $snapshot['horizon_pools'][1];

    // Zero available, and a faulted machine is part of the shortage: critical.
    expect($zeroReady['health_state'] === 'critical' && $zeroReady['health_reason'] === 'spare_capacity_critical', 'zero-available pool with a fault was not critical');
    expect((int) $zeroReady['spare_faulted'] === 1, 'faulted spare was not counted as faulted');
    expect((int) $zeroReady['spare_maintenance'] === 1, 'maintenance spare was not counted as withheld');

    // Zero available because every machine is in an active session and nothing is
    // broken: low spare capacity is a warning, not a fault.
    expect($fullyUsed['health_state'] === 'warning' && $fullyUsed['health_reason'] === 'low_spare_capacity', 'fully utilised pool with nothing broken should be a warning');
    expect((int) $fullyUsed['spare_faulted'] === 0, 'in-use machines must not be counted as faulted spares');
    expect((int) $fullyUsed['machines_with_sessions'] === 2, 'in-use machines were not counted as in use');
};
$tests['a single unavailable spare while capacity remains is informational, not incomplete'] = static function (): void {
    // Exactly one unavailable machine while ready capacity remains is an
    // informational observation, never a fault and never "incomplete". The estate
    // rollup must count it under pools_informational (additive, non-alerting
    // visibility) and leave pools_incomplete at zero.
    $responses = successfulResponses();
    $responses['rest/inventory/v1/desktop-pools'] = [
        ['id' => 'one-down', 'name' => 'One Down', 'source' => 'INSTANT_CLONE', 'enabled' => true],
    ];
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = [];
    $responses['rest/inventory/v1/machines?page=1&size=100'] = [
        ['id' => 'a1', 'desktop_pool_id' => 'one-down', 'state' => 'AVAILABLE'],
        ['id' => 'a2', 'desktop_pool_id' => 'one-down', 'state' => 'AVAILABLE'],
        ['id' => 'a3', 'desktop_pool_id' => 'one-down', 'state' => 'AGENT_UNREACHABLE'],
    ];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $pool = $snapshot['horizon_pools'][0];
    expect($pool['health_state'] === 'info' && $pool['health_reason'] === 'one_machine_unavailable', 'a single unavailable spare with capacity remaining should be informational');
    expect((int) $pool['spare_ready'] === 2 && (int) $pool['spare_unready'] === 1, 'ready/unready spare counts were not as expected for the informational case');
    $summary = $snapshot['horizon_pools_summary'];
    expect($summary['pools_informational'] === 1, 'the informational pool was not counted in the estate rollup');
    expect($summary['pools_incomplete'] === 0, 'an informational pool must never be counted as incomplete');
    expect($summary['state'] === 'info', 'an estate with only an informational pool should roll up to info');
};
$tests['machine state taxonomy classifies placement health and issues independently'] = static function (): void {
    // Ready and in-use are both healthy; only one is free capacity.
    $ready = PodCollector::classifyMachineState('AVAILABLE', false, false);
    expect($ready['placement'] === 'ready' && $ready['state'] === 'ok' && $ready['issue'] === false, 'AVAILABLE misclassified');
    $inUse = PodCollector::classifyMachineState('CONNECTED', true, false);
    expect($inUse['placement'] === 'none' && $inUse['state'] === 'ok' && $inUse['issue'] === false, 'in-use machine misclassified');
    // A recently disconnected session is preserved and reconnectable: the user
    // holds the machine and can log back in, so it is healthy, unflagged, and
    // counts as in-session (not free, not faulted). sessionDisconnected=true,
    // disconnectStuck=false.
    $idle = PodCollector::classifyMachineState('DISCONNECTED', false, false, 1, true, false);
    expect($idle['state'] === 'ok', 'a reconnectable disconnected session should be healthy, not flagged');
    expect($idle['issue'] === false, 'a disconnected session is not a problem machine');
    expect($idle['placement'] === 'none', 'a fresh disconnected session counts as in-session, not a spare');
    expect($idle['reason_code'] === 'machine_session_disconnected', 'disconnected machine lost its reason code');
    // Once it has outlived its reclaim window it is stuck: unavailable to others
    // and a genuine down condition, so critical. disconnectStuck=true.
    $stuckDisc = PodCollector::classifyMachineState('DISCONNECTED', false, false, 1, true, true);
    expect($stuckDisc['state'] === 'critical', 'a stuck disconnected session should be critical');
    expect($stuckDisc['issue'] === true, 'a stuck disconnected session is a problem machine');
    expect($stuckDisc['placement'] === 'faulted', 'a stuck disconnected session is unavailable capacity');
    expect($stuckDisc['reason_code'] === 'session_disconnected_stuck', 'stuck disconnected lost its reason code');

    // A fault on an in-use machine is still a fault, just not free capacity.
    $faultedInUse = PodCollector::classifyMachineState('ERROR', true, false);
    expect($faultedInUse['issue'] === true, 'a fault on an in-use machine must not be suppressed');
    expect($faultedInUse['placement'] === 'none', 'an in-use machine must never count as placement capacity');

    // Benign, expected to become ready, and not a problem.
    $pending = PodCollector::classifyMachineState('PROVISIONING', false, false);
    expect($pending['placement'] === 'pending' && $pending['state'] === 'info' && $pending['issue'] === false, 'transitional machine misclassified');
    $stuck = PodCollector::classifyMachineState('PROVISIONING', false, false, 7);
    expect($stuck['state'] === 'warning' && $stuck['reason_code'] === 'machine_transitional_too_long', 'stuck transitional machine should warn');

    // Intentionally withheld.
    $held = PodCollector::classifyMachineState('AVAILABLE', false, true);
    expect($held['placement'] === 'held' && $held['issue'] === false && $held['reason_code'] === 'maintenance_mode', 'maintenance machine misclassified');
    expect($held['state'] === 'warning', 'maintenance is out of service and should warn, not stay silent');

    // Vendor-documented problem states are critical issues.
    foreach (['AGENT_UNREACHABLE', 'AGENT_ERR_NEED_REBOOT', 'AGENT_CONFIG_ERROR', 'PROVISIONING_ERROR', 'ALREADY_USED'] as $problem) {
        $row = PodCollector::classifyMachineState($problem, false, false);
        expect($row['issue'] === true && $row['placement'] === 'faulted', "$problem should be a faulted issue");
        expect($row['state'] === 'critical', "$problem is a genuine down condition and should be critical");
    }

    // An unrecognized state is reported, never scored, and never a warning.
    $unknownWord = PodCollector::classifyMachineState('SOME_FUTURE_STATE', false, false);
    expect($unknownWord['state'] === 'incomplete', 'unrecognized state must not be reported as a warning');
    expect($unknownWord['issue'] === false, 'unrecognized state must not count as a problem machine');
    expect($unknownWord['recognized'] === false, 'unrecognized state must be flagged as unrecognized');
    expect($unknownWord['placement'] === 'none', 'unrecognized state must not be scored for capacity');

    // Vendor reports UNKNOWN as a problem machine, so we follow it for counting
    // while still not claiming to know what is wrong.
    $vendorUnknown = PodCollector::classifyMachineState('UNKNOWN', false, false);
    expect($vendorUnknown['state'] === 'incomplete' && $vendorUnknown['issue'] === true, 'UNKNOWN should count as a vendor problem machine');
};
$tests['unrecognized and pending spares never manufacture a problem machine'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/inventory/v1/desktop-pools'] = [
        ['id' => 'pending-only', 'name' => 'Pending Only', 'source' => 'INSTANT_CLONE', 'enabled' => true],
        ['id' => 'held-only', 'name' => 'Held Only', 'source' => 'INSTANT_CLONE', 'enabled' => true],
        ['id' => 'unknown-only', 'name' => 'Unknown Only', 'source' => 'INSTANT_CLONE', 'enabled' => true],
    ];
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = [];
    $responses['rest/inventory/v1/machines?page=1&size=100'] = [
        ['id' => 'p1', 'desktop_pool_id' => 'pending-only', 'state' => 'PROVISIONING'],
        ['id' => 'p2', 'desktop_pool_id' => 'pending-only', 'state' => 'CUSTOMIZING'],
        ['id' => 'h1', 'desktop_pool_id' => 'held-only', 'state' => 'MAINTENANCE'],
        ['id' => 'h2', 'desktop_pool_id' => 'held-only', 'state' => 'DISABLED'],
        ['id' => 'x1', 'desktop_pool_id' => 'unknown-only', 'state' => 'SOME_FUTURE_STATE'],
    ];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $byName = [];
    foreach ($snapshot['horizon_pools'] as $pool) $byName[$pool['name']] = $pool;

    // These pools have no available machines, so they are capacity-critical, but
    // the machines themselves are benign: pending, withheld, or merely unrecognized
    // must never be counted as problem machines.
    expect((int) $byName['Pending Only']['spare_pending'] === 2, 'pending spares were not counted as pending');
    expect((int) $byName['Pending Only']['spare_faulted'] === 0, 'pending spares must not be counted as faulted');

    expect((int) $byName['Held Only']['spare_maintenance'] === 2, 'withheld spares were not counted as withheld');
    expect((int) $byName['Held Only']['spare_faulted'] === 0, 'withheld spares must not be counted as faulted');

    expect((int) $byName['Unknown Only']['spare_unrecognized'] === 1, 'unrecognized spare was not recorded');
    expect((int) $byName['Unknown Only']['spare_faulted'] === 0, 'an unrecognized state must not be counted as faulted');
    expect((int) $snapshot['horizon_pools_summary']['issue_machines'] === 0, 'benign and unrecognized states must not inflate problem machines');

    // The published state distribution must expose the classification so a
    // mishandled state is visible without collector filesystem access.
    $unrecognized = array_values(array_filter($snapshot['horizon_pool_machine_states'], static fn (array $row): bool => ($row['machine_state'] ?? '') === 'SOME_FUTURE_STATE'))[0] ?? [];
    expect((int) ($unrecognized['recognized'] ?? 1) === 0, 'state distribution did not flag the unrecognized state');
    expect((int) ($unrecognized['issue'] ?? 1) === 0, 'state distribution marked an unrecognized state as an issue');
};
$tests['every machine row state agrees with the aggregate counts'] = static function (): void {
    $responses = successfulResponses();
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $rowIssues = count(array_filter($snapshot['horizon_pool_machines'], static fn (array $row): bool => (int) ($row['issue'] ?? 0) === 1));
    $poolIssues = 0;
    foreach ($snapshot['horizon_pools'] as $pool) $poolIssues += (int) ($pool['issue_machines'] ?? 0);
    expect($rowIssues === $poolIssues, "per-machine issue rows ($rowIssues) disagree with pool issue counts ($poolIssues)");
    foreach ($snapshot['horizon_pools'] as $pool) {
        $parts = (int) $pool['spare_ready'] + (int) $pool['spare_pending'] + (int) $pool['spare_occupied']
            + (int) $pool['spare_maintenance'] + (int) $pool['spare_faulted'] + (int) $pool['spare_unrecognized'];
        expect($parts === (int) $pool['spare_total'], 'spare breakdown does not reconcile with spare_total for pool ' . (string) $pool['name']);
        // Every machine must land in exactly one bucket. Dropping a state from both
        // in-use and spare accounting is how a machine becomes invisible.
        $accounted = (int) $pool['machines_with_sessions'] + (int) $pool['spare_total'];
        expect($accounted === (int) $pool['machines_total'], 'machines are unaccounted for in pool ' . (string) $pool['name'] . ": $accounted of " . (string) $pool['machines_total']);
    }
};
$tests['a recently disconnected session counts as in-session, not unavailable'] = static function (): void {
    // A disconnected session that has not outlived its reclaim window is normal:
    // the user holds the machine and can reconnect. It counts as in-session, is
    // healthy and unflagged, and is not a spare and not a problem machine.
    $responses = successfulResponses();
    $responses['rest/inventory/v1/desktop-pools'] = [
        ['id' => 'ft', 'name' => 'Floating', 'source' => 'INSTANT_CLONE', 'enabled' => true],
    ];
    $recentMs = (time() - 60) * 1000; // disconnected one minute ago
    $machines = [];
    $sessions = [];
    for ($i = 1; $i <= 6; $i++) {
        $machines[] = ['id' => "c$i", 'desktop_pool_id' => 'ft', 'state' => 'CONNECTED'];
        $sessions[] = ['machine_id' => "c$i", 'session_state' => 'CONNECTED'];
    }
    for ($i = 1; $i <= 2; $i++) {
        $machines[] = ['id' => "d$i", 'desktop_pool_id' => 'ft', 'state' => 'DISCONNECTED'];
        $sessions[] = ['machine_id' => "d$i", 'session_state' => 'DISCONNECTED', 'disconnected_time' => $recentMs];
    }
    for ($i = 1; $i <= 3; $i++) $machines[] = ['id' => "a$i", 'desktop_pool_id' => 'ft', 'state' => 'AVAILABLE'];
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = $sessions;
    $responses['rest/inventory/v1/machines?page=1&size=100'] = $machines;

    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $pool = $snapshot['horizon_pools'][0];
    expect((int) $pool['machines_total'] === 11, 'machine total changed');
    expect((int) $pool['machines_with_sessions'] === 8, 'recent disconnected sessions should count as in-session, got ' . (string) $pool['machines_with_sessions']);
    expect((int) $pool['spare_ready'] === 3, 'available spares miscounted');
    expect((int) $pool['spare_unready'] === 0, 'a recent disconnected session is not unavailable, got ' . (string) $pool['spare_unready']);
    expect((int) $pool['spare_faulted'] === 0, 'a recent disconnected session is not a fault');
    expect($pool['health_state'] === 'ok', 'a pool with ready capacity and only recent disconnects should be healthy');
    expect((int) $snapshot['horizon_pools_summary']['issue_machines'] === 0, 'recent disconnected sessions are not problem machines');
};
$tests['a disconnected session stuck past the fallback cap is unavailable and critical'] = static function (): void {
    // Pool has no readable disconnect policy, so the global fallback cap governs.
    // A session disconnected longer than the cap is stuck: unavailable and critical.
    $responses = successfulResponses();
    $responses['rest/inventory/v1/desktop-pools'] = [
        ['id' => 'ft', 'name' => 'Floating', 'source' => 'INSTANT_CLONE', 'enabled' => true],
    ];
    $stuckMs = (time() - 5 * 3600) * 1000;  // disconnected 5h ago; fallback cap is 4h
    $freshMs = (time() - 120) * 1000;
    $machines = [
        ['id' => 'stuck1', 'desktop_pool_id' => 'ft', 'state' => 'DISCONNECTED'],
        ['id' => 'fresh1', 'desktop_pool_id' => 'ft', 'state' => 'DISCONNECTED'],
        ['id' => 'r1', 'desktop_pool_id' => 'ft', 'state' => 'AVAILABLE'],
    ];
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = [
        ['machine_id' => 'stuck1', 'session_state' => 'DISCONNECTED', 'disconnected_time' => $stuckMs],
        ['machine_id' => 'fresh1', 'session_state' => 'DISCONNECTED', 'disconnected_time' => $freshMs],
    ];
    $responses['rest/inventory/v1/machines?page=1&size=100'] = $machines;

    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $pool = $snapshot['horizon_pools'][0];
    expect((int) $pool['machines_with_sessions'] === 1, 'only the fresh disconnect counts as in-session, got ' . (string) $pool['machines_with_sessions']);
    expect((int) $pool['spare_faulted'] === 1, 'the stuck disconnect should be a faulted spare, got ' . (string) $pool['spare_faulted']);
    expect((int) $pool['spare_ready'] === 1, 'available spare miscounted');
    expect((int) $snapshot['horizon_pools_summary']['issue_machines'] === 1, 'the stuck disconnect is a problem machine');
    $stuck = array_values(array_filter($snapshot['horizon_pool_machines'], static fn (array $m): bool => ($m['id'] ?? '') === 'stuck1'))[0] ?? [];
    expect(($stuck['severity'] ?? '') === 'critical', 'a stuck disconnect should be critical');
    expect(($stuck['issue_reason'] ?? '') === 'session_disconnected_stuck', 'stuck disconnect reason code missing');
    expect((int) ($stuck['disconnected_seconds'] ?? 0) >= 5 * 3600 - 60, 'stuck disconnect duration was not carried for the UI message');
};
$tests['the pool logoff timer governs stuck detection, capped by the fallback'] = static function (): void {
    // pool-after-30: AFTER 30m. pool-long: AFTER 600m but the 4h fallback caps it.
    $responses = successfulResponses();
    $responses['rest/inventory/v1/desktop-pools'] = [
        ['id' => 'p30', 'name' => 'After30', 'source' => 'INSTANT_CLONE', 'enabled' => true,
            'settings' => ['session_settings' => ['disconnected_session_timeout_policy' => 'AFTER', 'disconnected_session_timeout_minutes' => 30]]],
        ['id' => 'plong', 'name' => 'After600', 'source' => 'INSTANT_CLONE', 'enabled' => true,
            'settings' => ['session_settings' => ['disconnected_session_timeout_policy' => 'AFTER', 'disconnected_session_timeout_minutes' => 600]]],
    ];
    $ago = static fn (int $seconds): int => (time() - $seconds) * 1000;
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = [
        ['machine_id' => 'p30_over', 'session_state' => 'DISCONNECTED', 'disconnected_time' => $ago(45 * 60)],  // > 30m pool timer -> stuck
        ['machine_id' => 'p30_under', 'session_state' => 'DISCONNECTED', 'disconnected_time' => $ago(20 * 60)], // < 30m -> fresh
        ['machine_id' => 'plong_capped', 'session_state' => 'DISCONNECTED', 'disconnected_time' => $ago(5 * 3600)], // < 600m pool but > 4h cap -> stuck
    ];
    $responses['rest/inventory/v1/machines?page=1&size=100'] = [
        ['id' => 'p30_over', 'desktop_pool_id' => 'p30', 'state' => 'DISCONNECTED'],
        ['id' => 'p30_under', 'desktop_pool_id' => 'p30', 'state' => 'DISCONNECTED'],
        ['id' => 'r30', 'desktop_pool_id' => 'p30', 'state' => 'AVAILABLE'],
        ['id' => 'plong_capped', 'desktop_pool_id' => 'plong', 'state' => 'DISCONNECTED'],
        ['id' => 'rlong', 'desktop_pool_id' => 'plong', 'state' => 'AVAILABLE'],
    ];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $sev = [];
    foreach ($snapshot['horizon_pool_machines'] as $m) $sev[$m['id']] = $m['severity'] ?? '';
    expect(($sev['p30_over'] ?? '') === 'critical', 'disconnected past the pool 30m timer should be stuck/critical');
    expect(($sev['p30_under'] ?? '') === 'ok', 'disconnected under the pool 30m timer should be fresh/ok, got ' . (string) ($sev['p30_under'] ?? ''));
    expect(($sev['plong_capped'] ?? '') === 'critical', 'the fallback cap should flag even when the pool timer is longer');
};

$tests['active machines with bad Horizon state remain selectable evidence'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/inventory/v1/sessions?page=1&size=100'] = [
        ['machine_id' => 'a2', 'session_state' => 'CONNECTED', 'user_name' => 'must-not-persist'],
    ];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    $issue = array_values(array_filter($snapshot['horizon_pool_machine_issues'], static fn (array $row): bool => ($row['id'] ?? '') === 'a2'))[0] ?? [];
    $detail = array_values(array_filter($snapshot['horizon_pool_machines'], static fn (array $row): bool => ($row['id'] ?? '') === 'a2'))[0] ?? [];
    expect(($issue['has_session'] ?? 0) === 1, 'active issue machine did not retain session-presence evidence');
    expect(($detail['has_session'] ?? 0) === 1, 'all-machine inventory lost session-presence evidence');
    expect(($issue['issue_reason'] ?? '') === 'machine_state_error', 'active issue machine reason changed');
    expect(! str_contains(json_encode($snapshot, JSON_THROW_ON_ERROR), 'must-not-persist'), 'session user identity leaked into issue evidence');
};
$tests['issue details and unhealthy service evidence are bounded'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/monitor/v3/connection-servers'][0]['services'] = [
        ['name' => 'CRL_PREFETCH', 'status' => 'DOWN'],
        ['name' => 'MESSAGE_BUS', 'status' => 'STOPPED'],
    ];
    $config = testConfig();
    $config['machine_detail_limit'] = 1;
    $config['machine_issue_limit'] = 1;
    $config['unhealthy_service_limit'] = 1;
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect($config, ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    expect(count($snapshot['horizon_pool_machines']) === 1, 'machine detail limit was not enforced');
    expect($snapshot['horizon_api_summary']['machine_details_total'] === 12, 'authoritative machine total was reduced to the detail limit');
    expect($snapshot['horizon_api_summary']['machine_details_truncated'] === 1, 'machine detail truncation was not disclosed');
    expect(count($snapshot['horizon_pool_machine_issues']) === 1, 'machine issue detail limit was not enforced');
    expect($snapshot['horizon_api_summary']['machine_issues_total'] === 10, 'authoritative issue total was reduced to the detail limit');
    expect($snapshot['horizon_api_summary']['machine_issues_truncated'] === 1, 'machine issue truncation was not disclosed');
    expect(count($snapshot['horizon_pod_members'][0]['unhealthy_services']) === 1, 'service detail limit was not enforced');
    expect($snapshot['horizon_pod_members'][0]['unhealthy_services'][0]['name'] === 'MESSAGE_BUS', 'actionable unhealthy service name was not retained');
    expect($snapshot['horizon_pod_members'][0]['service_observations'][0]['name'] === 'CRL_PREFETCH', 'CRL Prefetch observation was not retained');
    expect($snapshot['horizon_pod_members'][0]['unhealthy_services_truncated'] === 0, 'informational observations incorrectly consumed the actionable service limit');
    expect($snapshot['horizon_api_summary']['service_details_truncated'] === 0, 'informational observations incorrectly marked actionable service evidence truncated');
    expect($snapshot['horizon_central_meta']['inventory_complete'] === 0, 'truncated issue evidence incorrectly reported complete');
};
$tests['sanitized three-member healthy pod keeps CRL Prefetch informational'] = static function (): void {
    $responses = successfulResponses();
    foreach ($responses['rest/monitor/v3/connection-servers'] as &$member) {
        $member['services'] = [['name' => 'CRL_PREFETCH', 'status' => 'DOWN']];
    }
    unset($member);
    $responses['rest/monitor/v3/gateways'] = [];
    foreach ($responses['rest/inventory/v1/machines?page=1&size=100'] as &$machine) {
        $machine['state'] = 'AVAILABLE';
    }
    unset($machine);
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(
        testConfig(),
        ['username' => 'reader', 'password' => str_repeat('x', 12)]
    );
    expect($snapshot['horizon_health_summary']['platform_health_state'] === 'ok', 'healthy platform was contaminated by CRL Prefetch');
    expect($snapshot['horizon_health_summary']['dependency_health_state'] === 'ok', 'healthy dependencies were not OK');
    expect($snapshot['horizon_health_summary']['capacity_health_state'] === 'ok', 'healthy capacity was not OK');
    expect($snapshot['horizon_health_summary']['collector_health_state'] === 'ok', 'fresh collector was not OK');
    expect($snapshot['horizon_health_summary']['overall_health_state'] === 'ok', 'healthy pod overall state was not OK');
    expect($snapshot['horizon_pod_summary']['state'] === 'ok', 'pod summary no longer represents platform only');
    expect($snapshot['horizon_conditions'] === [], 'informational CRL Prefetch created an actionable condition');
    expect(count($snapshot['horizon_observations']) === 1, 'pod-wide CRL Prefetch observations were not grouped');
    expect($snapshot['horizon_observations'][0]['reason_code'] === 'crl_prefetch_not_running', 'CRL Prefetch reason changed');
    expect($snapshot['horizon_observations'][0]['object_count'] === 3, 'CRL Prefetch pod-wide member count is wrong');
    expect($snapshot['horizon_pod_summary']['gateways_total'] === 0, 'no-gateway fixture was not retained');
};
$tests['condition history persists and records recovery'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/monitor/v3/connection-servers'][0]['services'] = [['name' => 'MESSAGE_BUS', 'status' => 'DOWN']];
    $credential = ['username' => 'reader', 'password' => str_repeat('x', 12)];
    $collector = new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses));
    $first = $collector->collect(testConfig(), $credential);
    $second = $collector->collect(testConfig(), $credential, $first);
    $condition = array_values(array_filter($second['horizon_conditions'], static fn (array $item): bool => ($item['object_ref'] ?? '') === 'abc-vcs1'))[0] ?? [];
    expect(($condition['consecutive_samples'] ?? 0) === 2, 'condition consecutive sample count did not persist');
    expect(($condition['first_seen_utc'] ?? '') === ($first['horizon_conditions'][0]['first_seen_utc'] ?? ''), 'condition first-seen timestamp changed');

    $healthyResponses = successfulResponses();
    $recovered = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($healthyResponses)))->collect(testConfig(), $credential, $second);
    $history = array_values(array_filter($recovered['horizon_condition_history'], static fn (array $item): bool => ($item['condition_id'] ?? '') === ($condition['condition_id'] ?? '')))[0] ?? [];
    expect(isset($history['resolved_utc']), 'recovered condition was not retained with a resolution timestamp');
};
$tests['replication and gateway failures require persistence'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/monitor/v3/connection-servers'][0]['cs_replications'][0]['status'] = 'ERROR';
    $responses['rest/monitor/v3/gateways'][0]['status'] = 'STALE';
    $credential = ['username' => 'reader', 'password' => str_repeat('x', 12)];
    $collector = new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses));
    $transient = $collector->collect(testConfig(), $credential);
    expect($transient['horizon_configuration_replications'][0]['state'] === 'info', 'first replication failure was not transient');
    expect($transient['horizon_gateways'][0]['state'] === 'info', 'first gateway failure was not transient');
    expect($transient['horizon_health_summary']['platform_health_state'] === 'info', 'transient platform evidence became actionable');

    $sustained = $collector->collect(testConfig(), $credential, $transient);
    expect($sustained['horizon_configuration_replications'][0]['state'] === 'warning', 'sustained replication failure did not warn');
    expect($sustained['horizon_gateways'][0]['state'] === 'warning', 'sustained gateway failure did not warn');
    expect($sustained['horizon_health_summary']['platform_health_state'] === 'warning', 'sustained platform degradation did not warn');

    $gatewayConditions = array_values(array_filter(
        $sustained['horizon_conditions'] ?? [],
        static fn (array $condition): bool => strpos((string) ($condition['reason_code'] ?? ''), 'gateway_') === 0
    ));
    expect($gatewayConditions !== [], 'sustained gateway warning produced no condition');
    expect(
        str_contains((string) ($gatewayConditions[0]['evidence'] ?? ''), 'status=STALE'),
        'gateway condition evidence does not carry the reported status'
    );
    expect(
        $gatewayConditions[0]['object_ref'] === 'abc-horizon-gw',
        'gateway condition does not name the gateway'
    );
};
$tests['an invalid connection server certificate condition states the real reason'] = static function (): void {
    $responses = successfulResponses();
    foreach ($responses['rest/monitor/v3/connection-servers'] as &$member) {
        $member['certificate'] = ['valid' => false];
    }
    unset($member);
    $credential = ['username' => 'reader', 'password' => str_repeat('x', 12)];
    $collector = new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses));
    $first = $collector->collect(testConfig(), $credential);
    $sustained = $collector->collect(testConfig(), $credential, $first);

    $certConditions = array_values(array_filter(
        $sustained['horizon_conditions'] ?? [],
        static fn (array $c): bool => ($c['scope'] ?? '') === 'server' && ($c['reason_code'] ?? '') === 'active_certificate_invalid'
    ));
    expect($certConditions !== [], 'invalid certificate produced no server condition');
    $evidence = (string) ($certConditions[0]['evidence'] ?? '');
    expect(str_contains($evidence, 'active certificate invalid'), 'certificate condition evidence does not state the certificate problem');
    expect(stripos($evidence, 'redundancy') === false, 'certificate condition still uses the generic redundancy sentence');
    expect(str_contains($evidence, 'status=OK'), 'certificate condition evidence dropped the Horizon status context');
};
$tests['pod snapshot fans out to every member device by default'] = static function (): void {
    $pod = ['site' => 'abc', 'dns_suffix' => 'example.test', 'display_device' => 'abc-vcs2.example.test'];
    $snapshot = ['horizon_pod_members' => [
        ['name' => 'ABC-VCS1'],
        ['name' => 'ABC-VCS2'],                 // resolves to the display device; must dedupe
        ['name' => 'ABC-HORIZON-GW'],
        ['name' => 'abc-vcs1.example.test'],     // already an FQDN; must dedupe with ABC-VCS1
        'not-an-array',
        ['name' => ''],
    ]];
    $targets = HorizonCentralRuntime::publishTargets($pod, $snapshot);
    expect(
        $targets === ['abc-vcs2.example.test', 'abc-vcs1.example.test', 'abc-horizon-gw.example.test'],
        'fan-out target set incorrect: ' . implode(',', $targets)
    );
    $optedOut = HorizonCentralRuntime::publishTargets($pod + ['publish_to_members' => false], $snapshot);
    expect(
        $optedOut === ['abc-vcs2.example.test'],
        'publish_to_members=false did not restrict fan-out to the display device: ' . implode(',', $optedOut)
    );
};
$tests['optional vendor metrics are fail-soft and expose mismatch'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/monitor/v1/health-metrics'] = ['warning_count' => 2, 'error_count' => 1];
    $responses['rest/monitor/v1/system-metrics'] = ['unknown_count' => 3, 'problem_machine_count' => 4];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(
        testConfig(),
        ['username' => 'reader', 'password' => str_repeat('x', 12)]
    );
    expect($snapshot['horizon_vendor_metrics']['warnings_total'] === 2, 'vendor warning count missing');
    expect($snapshot['horizon_vendor_metrics']['errors_total'] === 1, 'vendor error count missing');
    expect($snapshot['horizon_vendor_metrics']['unknown_total'] === 3, 'vendor unknown count missing');
    expect($snapshot['horizon_vendor_metrics']['problem_machines_total'] === 4, 'vendor problem-machine count missing');
    expect($snapshot['horizon_vendor_metrics']['problem_machine_mismatch'] === 6, 'problem-machine mismatch did not compare vendor and derived totals');
    expect($snapshot['horizon_api_summary']['state'] === 'ok', 'optional metrics made the authoritative snapshot partial');
};
$tests['Horizon UI consumes collector severity and separates observations'] = static function (): void {
    $source = (string) file_get_contents(dirname(__DIR__, 2) . '/librenms-overlay/includes/html/pages/device/apps/windows-agent.inc.php');
    expect(str_contains($source, "\$horizon_conditions = \$data['horizon_conditions']"), 'UI does not consume collector conditions');
    expect(str_contains($source, "\$condition['severity'] ?? \$condition['state']"), 'UI does not consume collector-provided severity');
    expect(str_contains($source, 'Informational observations'), 'UI does not separate informational observations');
    expect(str_contains($source, 'No standalone gateways configured'), 'UI does not explain the zero standalone-gateway state');
    expect(str_contains($source, "'Platform' => \$horizon_health_summary['platform_health_state']"), 'UI does not show independent platform health');
    expect(str_contains($source, "'Dependencies' => \$horizon_health_summary['dependency_health_state']"), 'UI does not show independent dependency health');
    expect(str_contains($source, "'Capacity' => \$horizon_health_summary['capacity_health_state']"), 'UI does not show independent capacity health');
    expect(str_contains($source, "'Collector' => \$horizon_health_summary['collector_health_state']"), 'UI does not show independent collector health');
};
$tests['cluster name is used when local pod name is empty'] = static function (): void {
    $responses = successfulResponses();
    $responses['rest/config/v1/environment-properties'] = ['local_pod_name' => '', 'cluster_name' => 'ABC Cluster'];
    $snapshot = (new PodCollector(static fn (): ApiSession => new FakeHorizonSession($responses)))->collect(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)]);
    expect($snapshot['pod_identity'] === 'ABC Cluster', 'cluster name did not supply pod identity fallback');
    expect($snapshot['horizon_pod_summary']['pod_name'] === 'ABC Cluster', 'cluster name did not supply pod display fallback');
};
$tests['absent configuration is a safe no-op'] = static function (): void {
    $root = sys_get_temp_dir() . '/horizon-absent-' . bin2hex(random_bytes(5));
    mkdir($root, 0700, true);
    expect(HorizonCentralRuntime::run(['librenms-root' => $root]) === 0, 'absent config should not activate collection');
    rmdir($root);
};
$tests['configuration helper manages pod lifecycle without manual edits'] = static function (): void {
    $dir = sys_get_temp_dir() . '/horizon-lifecycle-' . bin2hex(random_bytes(5));
    mkdir($dir, 0700, true);
    $envPath = $dir . '/.env';
    $configPath = $dir . '/pods.json';
    file_put_contents($envPath, "APP_KEY=unchanged\n");

    $base = ['config.php', 'pod', 'add', '--config', $configPath, '--env', $envPath];
    expect(HorizonCentralConfiguration::main([...$base, '--site', 'abc', '--dns-suffix', 'example.test', '--display-device', 'abc-vcs2.example.test']) === 0, 'pod add failed');
    expect(HorizonCentralConfiguration::main([...$base, '--site', 'abc', '--dns-suffix', 'example.test', '--display-device', 'abc-vcs1.example.test', '--warning-percent', '60']) === 0, 'pod update failed');
    $config = json_decode((string) file_get_contents($configPath), true, flags: JSON_THROW_ON_ERROR);
    expect(count($config['pods']) === 1, 'pod update created a duplicate');
    expect($config['pods'][0]['display_device'] === 'abc-vcs1.example.test' && $config['pods'][0]['pool_warning_percent'] === 60, 'pod update was not persisted');

    expect(HorizonCentralConfiguration::main(['config.php', 'pod', 'disable', '--config', $configPath, '--site', 'abc']) === 0, 'pod disable failed');
    expect(HorizonCentralConfiguration::main(['config.php', 'config', 'validate', '--config', $configPath, '--env', $envPath]) === 0, 'configuration validation failed');
    expect(HorizonCentralConfiguration::main(['config.php', 'pod', 'enable', '--config', $configPath, '--site', 'abc']) === 0, 'pod enable failed');
    expect(HorizonCentralConfiguration::main(['config.php', 'pod', 'remove', '--config', $configPath, '--site', 'abc']) === 0, 'pod remove failed');
    $config = json_decode((string) file_get_contents($configPath), true, flags: JSON_THROW_ON_ERROR);
    expect($config['pods'] === [], 'pod remove left configuration behind');

    unlink($envPath);
    unlink($configPath);
    rmdir($dir);
};
$tests['atomic env update is idempotent and secret-safe'] = static function (): void {
    $dir = sys_get_temp_dir() . '/horizon-config-' . bin2hex(random_bytes(5));
    mkdir($dir, 0700, true);
    $path = $dir . '/.env';
    file_put_contents($path, "APP_KEY=unchanged\nWINDOWS_AGENT_HORIZON_API_USERNAME=example-old\nWINDOWS_AGENT_HORIZON_API_USERNAME=example-duplicate\n");
    $fixtureValue = implode('-', ['fixture', 'value']);
    HorizonCentralConfiguration::updateEnv($path, ['WINDOWS_AGENT_HORIZON_API_USERNAME' => 'reader', 'WINDOWS_AGENT_HORIZON_API_PASSWORD' => $fixtureValue]);
    HorizonCentralConfiguration::updateEnv($path, ['WINDOWS_AGENT_HORIZON_API_USERNAME' => 'reader', 'WINDOWS_AGENT_HORIZON_API_PASSWORD' => $fixtureValue]);
    $contents = (string) file_get_contents($path);
    $parsed = HorizonCentralConfiguration::readEnv($path);
    expect(substr_count($contents, 'WINDOWS_AGENT_HORIZON_API_PASSWORD=') === 1, 'env update duplicated secret key');
    expect(substr_count($contents, 'WINDOWS_AGENT_HORIZON_API_USERNAME=') === 1, 'env update retained a duplicate username key');
    expect($parsed['WINDOWS_AGENT_HORIZON_API_PASSWORD'] === $fixtureValue, 'env secret did not round trip');
    expect($parsed['APP_KEY'] === 'unchanged', 'unrelated env value changed');
    $configPath = $dir . '/pods.json';
    file_put_contents($configPath, json_encode(['version' => 1, 'pods' => [testConfig()]], JSON_THROW_ON_ERROR));
    ob_start();
    $status = HorizonCentralConfiguration::main(['config.php', 'config', 'status', '--config', $configPath, '--env', $path]);
    $statusOutput = (string) ob_get_clean();
    expect($status === 0 && ! str_contains($statusOutput, $fixtureValue), 'sanitized status exposed a secret');
    unlink($path);
    expect(! is_file($path . '.horizon-backup'), 'temporary credential backup was retained after validation');
    unlink($configPath);
    rmdir($dir);
};
$tests['poll trigger is device-scoped deduplicated and poll-safe'] = static function (): void {
    $coordination = new FakeHorizonCoordination();
    $coordination->register([
        'site' => 'abc',
        'display_device' => 'abc-vcs2.example.test',
        'device_id' => 42,
    ]);
    expect(HorizonTriggerProducer::emitForDevice(42, 'abc-vcs2.example.test', $coordination), 'first display-device trigger was not queued');
    expect(! HorizonTriggerProducer::emitForDevice(42, 'abc-vcs2.example.test', $coordination), 'duplicate trigger was not deduplicated');
    expect(! HorizonTriggerProducer::emitForDevice(43, 'abc-vcs1.example.test', $coordination), 'unrelated device emitted a trigger');
    expect($coordination->consume() === 'abc' && $coordination->consume() === null, 'worker did not consume one deduplicated site');
    $coordination->failReads = true;
    expect(! HorizonTriggerProducer::emitForDevice(42, 'abc-vcs2.example.test', $coordination), 'coordination failure escaped the poll-safe producer');
};
$tests['distributed lock cooldown and fallback paths deduplicate collection'] = static function (): void {
    $coordination = new FakeHorizonCoordination();
    $coordinator = new HorizonCollectionCoordinator($coordination, 60, 60, 10);
    $collections = 0;
    $collect = static function () use (&$collections): array {
        $collections++;

        return ['fresh' => true];
    };
    expect($coordinator->collect('abc', false, $collect) === 'fresh', 'initial collection did not run');
    expect($coordinator->collect('abc', false, $collect) === 'cooldown', 'cooldown did not suppress a duplicate cycle');
    expect($collections === 1, 'duplicate cycle queried the pod');
    expect($coordinator->collect('abc', true, $collect) === 'fresh', 'explicit forced diagnostics did not bypass cooldown');
    $coordination->locks['abc'] = 'other-worker';
    expect($coordinator->collect('abc', true, $collect) === 'locked', 'shared lock did not exclude a competing worker');
    unset($coordination->locks['abc']);
    $coordination->cooldowns['abc'] = false;
    expect($coordinator->collect('abc', false, $collect) === 'fresh', 'five-minute fallback path could not collect without a trigger');
    expect($collections === 3, 'unexpected effective collection count');
};
$tests['discovery is add-only supports a single seed and preserves existing sites'] = static function (): void {
    $devices = [
        ['device_id' => 1, 'hostname' => 'abc-vcs1.example.test', 'status' => 1, 'disabled' => 0, 'has_application' => true, 'horizon_detected' => true],
        ['device_id' => 2, 'hostname' => 'def-vcs1.example.test', 'status' => 0, 'disabled' => 0, 'has_application' => false, 'horizon_detected' => false],
        ['device_id' => 3, 'hostname' => 'ghi-vcs2.example.test', 'status' => 1, 'disabled' => 0, 'has_application' => true, 'horizon_detected' => true],
    ];
    $existing = [[
        'site' => 'ghi',
        'dns_suffix' => 'example.test',
        'display_device' => 'ghi-vcs2.example.test',
    ]];
    $results = HorizonPodDiscovery::discover(
        $devices,
        $existing,
        'example.test',
        static fn (array $pod, string $seed): array => [
            'pod_identity' => strtoupper($pod['site']) . ' Pod',
            'discovered_connection_servers' => [
                $seed,
                $pod['site'] . '-vcs2.example.test',
            ],
        ]
    );
    expect(count($results) === 3, 'discovery did not group all sites');
    expect($results[0]['state'] === 'ready' && $results[0]['display_device'] === 'abc-vcs1.example.test', 'single-seed ready site was not proposed');
    expect(count($results[0]['members']) === 2, 'API-discovered additional member was lost');
    expect($results[1]['state'] === 'waiting-for-agent', 'no-agent site was not deferred');
    expect($results[2]['state'] === 'existing' && $results[2]['apply'] === false, 'existing pod was not preserved');
};
$tests['discovery reports TLS auth identity and cross-site ambiguity failures'] = static function (): void {
    $base = static fn (int $id, string $host): array => [
        'device_id' => $id, 'hostname' => $host, 'status' => 1, 'disabled' => 0,
        'has_application' => true, 'horizon_detected' => true,
    ];
    $devices = [
        $base(1, 'abc-vcs1.example.test'),
        $base(2, 'def-vcs1.example.test'),
        $base(3, 'ghi-vcs1.example.test'),
        $base(4, 'jkl-vcs1.example.test'),
        $base(5, 'mno-vcs1.example.test'),
    ];
    $results = HorizonPodDiscovery::discover(
        $devices,
        [],
        'example.test',
        static function (array $pod, string $seed): array {
            return match ($pod['site']) {
                'abc' => throw new HorizonFailure('tls_failed'),
                'def' => throw new HorizonFailure('authorization_failed'),
                'ghi' => throw new HorizonFailure('pod_identity_mismatch'),
                default => [
                    'pod_identity' => 'Shared Pod',
                    'discovered_connection_servers' => [$seed],
                ],
            };
        }
    );
    $states = array_column($results, 'state', 'site');
    expect($states['abc'] === 'tls-invalid', 'TLS failure classification changed');
    expect($states['def'] === 'unauthorized', 'authorization failure classification changed');
    expect($states['ghi'] === 'ambiguous', 'identity failure classification changed');
    expect($states['jkl'] === 'ambiguous' && $states['mno'] === 'ambiguous', 'duplicate pod identity was not blocked across sites');
};
$tests['discovery accepts site-named non-vcs connection servers and rejects other sites'] = static function (): void {
    $withThird = static function (string $name): array {
        $responses = successfulResponses();
        $responses['rest/monitor/v3/connection-servers'][2]['name'] = $name;
        $responses['rest/config/v2/connection-servers'][2]['name'] = $name;

        return $responses;
    };
    $discover = static function (array $responses): array {
        $collector = new PodCollector(static fn (string $endpoint): ApiSession => new FakeHorizonSession($responses));

        return $collector->discoverFromEndpoint(testConfig(), ['username' => 'reader', 'password' => str_repeat('x', 12)], 'abc-vcs1.example.test');
    };
    // A gateway-named server that is a real pod member belongs to the site.
    $snapshot = $discover($withThird('abc-horizon-gw'));
    expect(in_array('abc-horizon-gw.example.test', $snapshot['discovered_connection_servers'], true), 'site-named member not discovered');
    // A member named for another site still rejects the whole pod.
    $rejected = '';
    try { $discover($withThird('xyz-vcs1')); } catch (HorizonFailure $failure) { $rejected = $failure->reason; }
    expect($rejected === 'pod_member_name_mismatch', 'other-site member was accepted: ' . $rejected);
};
$tests['discovery back-off skips a rejected login for a day without alternating'] = static function (): void {
    $devices = [['device_id' => 1, 'hostname' => 'abc-vcs1.example.test', 'status' => 1, 'disabled' => 0, 'has_application' => true, 'horizon_detected' => true]];
    $calls = 0;
    $reject = static function () use (&$calls): array { $calls++; throw new HorizonFailure('authentication_failed'); };
    $run = static function (array $backoff, int $now, callable $validate) use ($devices): array {
        $skip = [];
        foreach ($backoff as $site => $entry) {
            if ($now - $entry['failed_at'] < HorizonCentralConfiguration::BACKOFF_SECONDS) $skip[$site] = $entry['reason'];
        }
        $results = HorizonPodDiscovery::discover($devices, [], 'example.test', $validate, $skip);

        return [$results[0]['state'], HorizonCentralConfiguration::nextBackoff($backoff, $results, $now)];
    };
    $t0 = 1_800_000_000;
    [$state, $backoff] = $run([], $t0, $reject);
    expect($state === 'unauthorized' && $backoff['abc']['failed_at'] === $t0 && $calls === 1, 'first rejection not recorded');
    // Two skipped runs keep the original time and make no login.
    foreach ([60, 120] as $offset) {
        [$state, $backoff] = $run($backoff, $t0 + $offset, $reject);
        expect($state === 'backoff' && $backoff['abc']['failed_at'] === $t0 && $calls === 1, 'skipped run logged in or moved the window');
    }
    // After a day it tries again; another rejection restarts the day.
    [$state, $backoff] = $run($backoff, $t0 + 86400, $reject);
    expect($state === 'unauthorized' && $calls === 2 && $backoff['abc']['failed_at'] === $t0 + 86400, 'back-off did not expire');
    // Success clears it; unreachable and TLS keep it unchanged.
    $kept = HorizonCentralConfiguration::nextBackoff($backoff, [['site' => 'abc', 'state' => 'unreachable']], $t0 + 86500);
    expect($kept === $backoff, 'unreachable changed the back-off');
    $kept = HorizonCentralConfiguration::nextBackoff($backoff, [['site' => 'abc', 'state' => 'tls-invalid']], $t0 + 86500);
    expect($kept === $backoff, 'TLS failure changed the back-off');
    // An agent briefly missing must not clear the wait: when it returns, still no login.
    $kept = HorizonCentralConfiguration::nextBackoff($backoff, [['site' => 'abc', 'state' => 'waiting-for-agent']], $t0 + 86410);
    expect($kept === $backoff, 'waiting-for-agent cleared the back-off');
    [$state] = $run($kept, $t0 + 86420, $reject);
    expect($state === 'backoff' && $calls === 2, 'restored agent logged in during the wait');
    [$state, $cleared] = $run([], $t0 + 86500, static fn (array $pod, string $seed): array => ['pod_identity' => 'ABC Pod', 'discovered_connection_servers' => [$seed]]);
    expect($state === 'ready' && HorizonCentralConfiguration::nextBackoff($backoff, [['site' => 'abc', 'state' => 'ready']], $t0 + 86500) === [], 'success did not clear the back-off');
};
$tests['discovery back-off state fails closed when unreadable or malformed'] = static function (): void {
    $path = tempnam(sys_get_temp_dir(), 'backoff');
    try {
        unlink($path);
        expect(HorizonCentralConfiguration::readBackoff($path) === [], 'missing state should mean no back-off');
        foreach (['not json', '[1,2]', '{"abc":{"failed_at":"soon","reason":"x"}}'] as $bad) {
            file_put_contents($path, $bad);
            $reason = '';
            try { HorizonCentralConfiguration::readBackoff($path); } catch (HorizonFailure $failure) { $reason = $failure->reason; }
            expect($reason === 'discovery_backoff_invalid', 'malformed back-off accepted: ' . $bad);
        }
        file_put_contents($path, '{"abc":{"failed_at":1800000000,"reason":"authentication_failed"}}');
        expect(HorizonCentralConfiguration::readBackoff($path)['abc']['failed_at'] === 1800000000, 'valid back-off not read');
    } finally { @unlink($path); }
};
$tests['capability manifest advertises the stable private integration contract'] = static function (): void {
    $path = dirname(__DIR__, 2) . '/librenms-overlay/tools/capabilities.json';
    $manifest = json_decode((string) file_get_contents($path), true, flags: JSON_THROW_ON_ERROR);
    expect($manifest['overlay_version'] === '0.6.36', 'overlay capability version mismatch');
    expect((int) ($manifest['capabilities']['horizon_discovery_backoff'] ?? 0) === 1, 'discovery back-off capability not advertised');
    expect((int) ($manifest['capabilities']['horizon_machine_state_taxonomy'] ?? 0) === 1, 'machine state taxonomy capability not advertised');
    expect((int) ($manifest['capabilities']['horizon_uniform_tab_summaries'] ?? 0) === 1, 'uniform tab summaries capability not advertised');
    expect((int) ($manifest['capabilities']['horizon_disconnected_stuck_detection'] ?? 0) === 1, 'disconnected stuck detection capability not advertised');
    expect((int) ($manifest['capabilities']['horizon_condition_reason_evidence'] ?? 0) === 1, 'condition reason evidence capability not advertised');
    expect((int) ($manifest['capabilities']['horizon_pod_view_on_all_members'] ?? 0) === 1, 'pod-view-on-all-members capability not advertised');
    expect((int) ($manifest['capabilities']['horizon_pool_availability_metrics'] ?? 0) === 1, 'pool availability metrics capability not advertised');
    expect($manifest['configuration_schema_version'] === 2, 'configuration schema version mismatch');
    expect($manifest['capabilities']['horizon_trigger_producer'] === 1, 'trigger capability missing');
    expect($manifest['capabilities']['horizon_central_worker'] === 1, 'worker capability missing');
    expect($manifest['capabilities']['horizon_pod_discovery'] === 1, 'discovery capability missing');
    expect($manifest['capabilities']['horizon_health_contract'] === 1, 'health-contract capability missing');
    expect($manifest['capabilities']['horizon_condition_history'] === 1, 'condition-history capability missing');
    expect($manifest['private_integration_api'] === ['minimum' => 1, 'maximum' => 1], 'private integration range changed');
};
$tests['worker enable creates trigger worker and independent five-minute fallback'] = static function (): void {
    $dir = sys_get_temp_dir() . '/horizon-worker-' . bin2hex(random_bytes(5));
    $root = $dir . '/librenms';
    $tools = $root . '/windows-agent-overlay';
    $units = $dir . '/units';
    mkdir($tools, 0700, true);
    mkdir($units, 0700, true);
    file_put_contents($tools . '/horizon-central-worker.php', "<?php\n");
    file_put_contents($tools . '/horizon-central-collector.php', "<?php\n");
    $config = $dir . '/pods.json';
    file_put_contents($config, json_encode(['version' => 2, 'pods' => [testConfig()]], JSON_THROW_ON_ERROR));
    $cron = $dir . '/legacy-cron';
    file_put_contents($cron, "# Managed by LibreNMS Windows Agent overlay; collection is inactive without local pod configuration.\n");
    $base = [
        'config.php', 'worker', 'enable',
        '--librenms-root', $root,
        '--config', $config,
        '--unit-dir', $units,
        '--cron-path', $cron,
        '--no-systemctl',
    ];
    expect(HorizonCentralConfiguration::main($base) === 0, 'worker enable failed');
    $worker = (string) file_get_contents($units . '/librenms-windows-agent-horizon-worker.service');
    $timer = (string) file_get_contents($units . '/librenms-windows-agent-horizon-fallback.timer');
    expect(str_contains($worker, 'horizon-central-worker.php'), 'trigger worker unit is incomplete');
    expect(str_contains($timer, 'OnUnitActiveSec=5min'), 'independent five-minute fallback is missing');
    expect(! is_file($cron), 'legacy collector cron was not retired');
    expect(HorizonCentralConfiguration::main([
        'config.php', 'worker', 'disable',
        '--unit-dir', $units,
        '--cron-path', $cron,
        '--no-systemctl',
    ]) === 0, 'worker disable failed');
    expect((glob($units . '/*') ?: []) === [], 'worker disable left unit files');
    unlink($config);
    unlink($tools . '/horizon-central-worker.php');
    unlink($tools . '/horizon-central-collector.php');
    rmdir($tools);
    rmdir($root);
    rmdir($units);
    rmdir($dir);
};
$tests['standard and explicit application polls share one credential-free trigger path'] = static function (): void {
    $root = dirname(__DIR__, 2);
    $wrapper = (string) file_get_contents($root . '/librenms-overlay/includes/polling/applications/windows-agent.inc.php');
    $parser = (string) file_get_contents($root . '/librenms-overlay/includes/windows-agent/parser.inc.php');
    $adapter = (string) file_get_contents($root . '/librenms-overlay/includes/windows-agent/compatibility.inc.php');
    $producer = (string) file_get_contents($root . '/librenms-overlay/tools/horizon-central-coordination.php');
    expect(str_contains($wrapper, 'Compatibility::poll') && str_contains($adapter, "'/parser.inc.php'"), 'applications module no longer uses the shared parser');
    expect(str_contains($parser, 'HorizonTriggerProducer::emitForDevice'), 'shared application parser does not emit the trigger');
    expect(str_contains($parser, 'trigger failure never fails device polling'), 'poll-safe trigger boundary is missing');
    expect(! str_contains($producer, 'WINDOWS_AGENT_HORIZON_API_PASSWORD'), 'poller trigger library references the Horizon credential');
    expect(! str_contains($producer, 'CurlApiSession'), 'poller trigger library can contact Horizon');
};
$tests['offline display remains an anchor while missing display or application is bounded'] = static function (): void {
    $source = (string) file_get_contents(dirname(__DIR__, 2) . '/librenms-overlay/tools/horizon-central-collector.php');
    expect(str_contains($source, "Device::findByHostname"), 'display anchor lookup is missing');
    expect(str_contains($source, "display_device_not_found"), 'deleted display device failure is not bounded');
    expect(str_contains($source, "windows_agent_application_not_found"), 'deleted display application failure is not bounded');
    expect(! preg_match('/registerPod[\\s\\S]{0,1200}->status/', $source), 'display-device down state incorrectly gates registration or collection');
};

$failed = 0;
foreach ($tests as $name => $test) {
    try {
        $test();
        echo "PASS {$name}\n";
    } catch (Throwable $failure) {
        $failed++;
        fwrite(STDERR, "FAIL {$name}: {$failure->getMessage()}\n");
    }
}
exit($failed === 0 ? 0 : 1);
