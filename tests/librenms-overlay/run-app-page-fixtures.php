<?php

declare(strict_types=1);

namespace { require_once __DIR__ . '/fixture-storage.inc.php'; }

namespace LibreNMS\RRD {
    final class RrdDefinition
    {
        public array $datasets = [];

        public static function make(): self
        {
            return new self();
        }

        public function addDataset(string $name, string $type, ?int $min = null, ?int $max = null): self
        {
            $this->datasets[] = [
                'name' => $name,
                'type' => $type,
                'min' => $min,
                'max' => $max,
            ];

            return $this;
        }
    }
}

namespace LibreNMS\Util {
    final class Url
    {
        public static function generate(array $vars): string
        {
            $url = PHP_SAPI === 'cli-server' ? '/fixture/' . rawurlencode(basename((string) ($_GET['render'] ?? 'sql-server-performance-counters.json'))) : '';
            $url .= '/' . rawurlencode($vars['page']) . '/';
            unset($vars['page']);
            foreach ($vars as $key => $value) $url .= rawurlencode((string) $key) . '=' . rawurlencode((string) $value) . '/';
            return $url;
        }
    }
}

namespace App\Facades {
    final class LibrenmsConfig
    {
        public static function get(string $key): int
        {
            return \LibreNMSAppPageTestState::$now;
        }
    }
}

namespace App\Models {
    final class Application
    {
        public int $app_id;
        public int $device_id = 0;
        public array $data = [];

        public function __construct(int $appId)
        {
            $this->app_id = $appId;
        }

        public static function query(): \WindowsAgentFixtureApplicationQuery { return new \WindowsAgentFixtureApplicationQuery(); }

        public static function find(int $appId): ?self
        {
            return \LibreNMSAppPageTestState::$application;
        }
    }
}

namespace {
    final class LibreNMSAppPageTestState
    {
        public static ?\App\Models\Application $application = null;
        public static array $updatedApplication = [];
        public static int $appId = 1;
        public static int $now = 1800000000;

        public static function reset(int $appId, array $initialData = []): void
        {
            self::$appId = $appId;
            self::$application = new \App\Models\Application($appId);
            self::$application->data = $initialData;
            self::$updatedApplication = [];
            \WindowsAgentFixtureStorage::reset(self::$application);
        }
    }

    final class LibreNMSAppPageDatastore
    {
        public function put(array $device, string $type, array $tags, array $fields): void
        {
            WindowsAgentFixtureStorage::datastoreWrite();
        }
    }

    final class LibreNMSAppPageFixtureApp implements ArrayAccess
    {
        public int $app_id;
        public int $device_id = 0;
        public array $data;

        public function __construct(int $appId, array $data)
        {
            $this->app_id = $appId;
            $this->data = $data;
        }

        public function offsetExists(mixed $offset): bool
        {
            return $offset === 'app_id';
        }

        public function offsetGet(mixed $offset): mixed
        {
            return $offset === 'app_id' ? $this->app_id : null;
        }

        public function offsetSet(mixed $offset, mixed $value): void
        {
            throw new RuntimeException('fixture app is read-only');
        }

        public function offsetUnset(mixed $offset): void
        {
            throw new RuntimeException('fixture app is read-only');
        }
    }

    function dbFetchCell(string $query, array $parameters): int
    {
        return LibreNMSAppPageTestState::$appId;
    }

    function dbInsert(array $values, string $table): int
    {
        throw new RuntimeException('dbInsert should not be called when fixture app_id exists');
    }

    function app(string $name): LibreNMSAppPageDatastore
    {
        if ($name !== 'Datastore') {
            throw new RuntimeException("Unexpected app service requested: $name");
        }

        return new LibreNMSAppPageDatastore();
    }

    function update_application(\App\Models\Application $application, string $response, array $fields, string $status): void
    {
        WindowsAgentFixtureStorage::save($application, $fields);
        LibreNMSAppPageTestState::$application = $application;
        LibreNMSAppPageTestState::$updatedApplication = [
            'app_id' => $application->app_id,
            'response' => $response,
            'fields' => $fields,
            'status' => $status,
        ];
    }

    function assertContainsText(string $html, string $needle, string $fixture): void
    {
        if (! str_contains($html, $needle)) {
            preg_match_all('/data-type="([^"]+)"/', $html, $matches);
            $renderedGraphTypes = array_values(array_unique($matches[1] ?? []));
            $graphContext = str_contains($needle, 'data-type=')
                ? '; rendered graph types: ' . implode(', ', $renderedGraphTypes)
                : '';
            throw new RuntimeException("$fixture app page is missing expected text: $needle$graphContext");
        }
    }

    function assertNotContainsText(string $html, string $needle, string $fixture): void
    {
        if (str_contains($html, $needle)) {
            throw new RuntimeException("$fixture app page contains unexpected text: $needle");
        }
    }

    function renderFixture(string $fixturePath, string $parserPath, string $pagePath): string
    {
        $fixture = json_decode((string) file_get_contents($fixturePath), true, flags: JSON_THROW_ON_ERROR);
        LibreNMSAppPageTestState::reset((int) $fixture['app_id'], $fixture['existing_application_data'] ?? []);
        preg_match('/(?:^|\s)utc=(\S+)/', (string) ($fixture['agent_data']['windows_agent'] ?? ''), $clock);
        LibreNMSAppPageTestState::$now = isset($fixture['now_utc'])
            ? (int) strtotime($fixture['now_utc'])
            : ((int) strtotime($clock[1] ?? '2026-10-27T18:00:00Z') + 60);
        WindowsAgentFixtureStorage::$now = LibreNMSAppPageTestState::$now;

        $agent_data = $fixture['agent_data'];
        $device = $fixture['device'];
        ob_start();
        include $parserPath;
        ob_end_clean();

        $vars = $fixture['page_vars'] ?? [];
        $app = new LibreNMSAppPageFixtureApp((int) $fixture['app_id'], LibreNMSAppPageTestState::$application?->data ?? []);
        ob_start();
        include $pagePath;
        return (string) ob_get_clean();
    }

    $repoRoot = dirname(__DIR__, 2);
    $parserPath = $repoRoot . '/librenms-overlay/includes/windows-agent/parser.inc.php';
    $pagePath = $repoRoot . '/librenms-overlay/includes/html/pages/device/apps/windows-agent.inc.php';
    $fixtureDir = __DIR__ . '/fixtures';
    $fixtures = glob($fixtureDir . '/*.json') ?: [];
    sort($fixtures);

    $stubRoot = sys_get_temp_dir() . '/windows-agent-app-page-fixture-stubs';
    @mkdir($stubRoot . '/includes/html', 0777, true);
    // Generic native Html::graphRow output from core cd03f8a076c38f90b4b238d557eb8285bd9fffca.
    // Preserve the escaped nested image in onmouseover, not just a flat graph image.
    $nativeGraphRow = (string) file_get_contents(__DIR__ . '/native-graph-row.html');
    file_put_contents($stubRoot . '/native-graph-row.html', $nativeGraphRow);
    file_put_contents(
        $stubRoot . '/includes/html/print-graphrow.inc.php',
        <<<'PHP'
<?php
$type = htmlspecialchars((string) ($graph_array['type'] ?? ''), ENT_QUOTES, 'UTF-8');
echo '<div class="graph-stub" data-type="' . $type . '">';
echo str_replace('__GRAPH_TYPE__', $type, file_get_contents(__DIR__ . '/../../native-graph-row.html'));
echo '</div>';
PHP
    );
    set_include_path($stubRoot . PATH_SEPARATOR . get_include_path());

    if (! is_file($parserPath) || ! is_file($pagePath)) {
        fwrite(STDERR, "Required overlay files were not found\n");
        exit(2);
    }

    $renderOnly = PHP_SAPI === 'cli-server'
        ? basename((string) ($_GET['render'] ?? ''))
        : '';
    foreach (array_slice($argv ?? [], 1) as $argument) {
        if (str_starts_with($argument, '--render=')) {
            $renderOnly = basename(substr($argument, strlen('--render=')));
        }
    }
    if ($renderOnly !== '') {
        $renderFixturePath = $fixtureDir . '/' . $renderOnly;
        if (! is_file($renderFixturePath)) {
            fwrite(STDERR, "Fixture not found: $renderOnly\n");
            exit(2);
        }

        if (PHP_SAPI === 'cli-server') {
            header('Content-Type: text/html; charset=utf-8');
            $themeClass = strtolower((string) ($_GET['theme'] ?? '')) === 'dark' ? ' class="dark"' : '';
            echo '<!doctype html><html lang="en"' . $themeClass . '><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">';
            echo '<title>Windows Agent application fixture</title>';
            echo '<link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/bootstrap@3.4.1/dist/css/bootstrap.min.css">';
            echo '<style>body{padding:20px;background:#f6f7f9}.tab-content{padding:15px;border:1px solid #ddd;border-top:0}.dark body{background:#252b31;color:#e6edf3}.dark .tab-content{border-color:#4b5563;background:#252b31}</style></head><body>';
        }

        echo renderFixture($renderFixturePath, $parserPath, $pagePath);
        if (PHP_SAPI === 'cli-server') {
            echo '</body></html>';
        }
        return;
    }

    $failed = 0;
    foreach ($fixtures as $fixturePath) {
        $name = basename($fixturePath);
        try {
            $fixture = json_decode((string) file_get_contents($fixturePath), true, flags: JSON_THROW_ON_ERROR);
            $html = renderFixture($fixturePath, $parserPath, $pagePath);

            preg_match_all('/data-type="(application_windows-agent_sql_server[a-z_]*)"/', $html, $sqlGraphTypes);
            foreach (array_unique($sqlGraphTypes[1]) as $sqlGraphType) {
                assertContainsText($html, str_replace('__GRAPH_TYPE__', $sqlGraphType, $nativeGraphRow), $name . ':native graph HTML must remain byte-identical:' . $sqlGraphType);
            }

            foreach ([
                'Health Overview',
                'id="windows-agent-overview"',
                'class="tab-pane active"',
                'data-toggle="tab"',
                'data-toggle="collapse"',
                'windows-agent-graph-collapse',
                'windows-agent-collapse-toggle',
                'glyphicon-chevron-down',
                'glyphicon-chevron-up',
            ] as $needle) {
                assertContainsText($html, $needle, $name);
            }

            foreach (($fixture['expect']['app_page']['contains'] ?? []) as $needle) {
                assertContainsText($html, $needle, $name);
            }

            foreach (($fixture['expect']['app_page']['not_contains'] ?? []) as $needle) {
                assertNotContainsText($html, $needle, $name);
            }

            $pageExpect = $fixture['expect']['app_page'] ?? [];
            if (isset($pageExpect['tabs'])) {
                preg_match_all('/<a href="#([^"]+)" aria-controls="[^"]+" role="tab"/', $html, $tabs);
                if (($tabs[1] ?? []) !== $pageExpect['tabs']) {
                    throw new RuntimeException($name . ' tab order differs: ' . implode(', ', $tabs[1] ?? []));
                }
            }
            if (isset($pageExpect['active_tab'])) {
                assertContainsText($html, '<div role="tabpanel" class="tab-pane active" id="' . $pageExpect['active_tab'] . '">', $name);
            }
            foreach (($pageExpect['panes'] ?? []) as $id => $checks) {
                $start = strpos($html, 'id="' . $id . '">');
                if ($start === false) {
                    throw new RuntimeException($name . ' missing pane ' . $id);
                }
                $end = strpos($html, '<div role="tabpanel"', $start + strlen($id));
                $pane = substr($html, $start, $end === false ? null : $end - $start);
                foreach (($checks['contains'] ?? []) as $needle) {
                    assertContainsText($pane, $needle, $name . ':' . $id);
                }
                foreach (($checks['not_contains'] ?? []) as $needle) {
                    assertNotContainsText($pane, $needle, $name . ':' . $id);
                }
            }

            echo 'PASS ' . $name . PHP_EOL;
        } catch (Throwable $ex) {
            $failed++;
            fwrite(STDERR, 'FAIL ' . $name . ': ' . $ex->getMessage() . PHP_EOL);
        }
    }

    exit($failed === 0 ? 0 : 1);
}
