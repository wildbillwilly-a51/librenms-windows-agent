<?php

namespace WindowsAgentOverlay;

final class TelemetryHealth
{
    public static function evaluate(array $sections, array $previous = [], ?int $now = null): array
    {
        $now ??= time();
        $state = 'unknown';
        $reason = 'no_payload';
        $responding = false;
        $observed = (string) ($previous['observed_utc'] ?? '');
        $expires = (int) ($previous['expires'] ?? 0);
        $accepted = (string) ($previous['accepted_utc'] ?? $previous['observed_utc'] ?? '');
        $acceptedExpires = (int) ($previous['accepted_expires'] ?? $previous['expires'] ?? 0);
        $header = $sections['windows_agent'] ?? '';
        if ($header !== '') {
            $state = 'malformed';
            $reason = 'invalid_metadata';
            $validTypes = true;
            foreach ($sections as $name => $value) {
                if (str_starts_with((string) $name, 'windows_agent') && ! is_string($value)) $validTypes = false;
            }
            if ($validTypes && is_string($header)
                && preg_match('/(?:^|\s)protocol=checkmk(?:_tcp)?(?:\s|$)/', $header)
                && preg_match('/(?:^|\s)utc=(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d{1,7})?(?:Z|[+-]\d{2}:\d{2}))(?:\s|$)/', $header, $match)) {
                try {
                    $date = new \DateTimeImmutable($match[1]);
                    $errors = \DateTimeImmutable::getLastErrors();
                    $stamp = $errors !== false && ($errors['warning_count'] || $errors['error_count']) ? false : $date->getTimestamp();
                } catch (\Exception) { $stamp = false; }
                if ($stamp !== false && preg_match('/(?:^|\s)version=cache_warming(?:\s|$)/', $header)) {
                    $state = 'unknown'; $reason = 'cache_warming'; $responding = true;
                } elseif ($stamp !== false && preg_match('/(?:^|\s)version=[0-9]+\.[0-9]+\.[0-9]+(?:\.[0-9]+)?(?:\s|$)/', $header)) {
                    $responding = true;
                    $observed = $match[1];
                    if ($stamp > $now + 120) {
                        $state = 'unknown'; $reason = 'clock_skew'; $expires = 0;
                    } elseif ($stamp > $now - 900 && $accepted !== '' && $stamp < (strtotime($accepted) ?: 0)) {
                        $state = 'unknown'; $reason = 'older_observation'; $expires = 0;
                    } else {
                        $expires = min($stamp, $now) + 900;
                        if ($accepted === $observed) $expires = min($expires, $acceptedExpires);
                        $state = $expires > $now ? 'current' : 'stale';
                        $reason = $state === 'current' ? '' : 'observation_expired';
                        if ($state === 'current') { $accepted = $observed; $acceptedExpires = $expires; }
                    }
                }
            }
        }
        return ['state' => $state, 'valid' => $state === 'current', 'observed_utc' => $observed,
            'expires' => $expires, 'checked_at' => $now, 'accepted_utc' => $accepted, 'accepted_expires' => $acceptedExpires,
            'reason' => $reason, 'responding' => $responding];
    }

    public static function metrics(array $health): array
    {
        return ['agent_data_valid' => $health['valid'] ? 1 : 0,
            'agent_data_state' => ['current' => 0, 'stale' => 1, 'unknown' => 2, 'malformed' => 3][$health['state']],
            'agent_data_observed' => strtotime($health['observed_utc']) ?: 0, 'agent_data_expires' => $health['expires']];
    }
}
