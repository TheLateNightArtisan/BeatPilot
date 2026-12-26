<?php

namespace App\Services;

use App\Models\FeatureAuditLog;
use App\Models\FeatureDefinition;
use App\Models\TenantFeatureFlag;
use Carbon\Carbon;

class FeatureFlagService
{
    /**
     * Check whether a feature is enabled for a specific vendor tenant.
     * Denies by default unless explicitly enabled for this tenant (or global default with no override).
     */
    public function isEnabled(string $tenantId, string $featureKey): bool
    {
        $flag = TenantFeatureFlag::withoutTenantScope()
            ->where('tenant_id', $tenantId)
            ->where('feature_key', $featureKey)
            ->first();

        if ($flag !== null) {
            return (bool) $flag->is_enabled;
        }

        $definition = FeatureDefinition::where('key', $featureKey)
            ->where('is_active', true)
            ->first();

        return $definition ? (bool) $definition->is_global_default : false;
    }

    /**
     * Return map of all active feature keys => enabled boolean for the given tenant.
     */
    public function getTenantFeatures(string $tenantId): array
    {
        $definitions = FeatureDefinition::where('is_active', true)->orderBy('key')->get();
        $flags = TenantFeatureFlag::withoutTenantScope()
            ->where('tenant_id', $tenantId)
            ->get()
            ->keyBy('feature_key');

        $result = [];
        foreach ($definitions as $def) {
            $flag = $flags->get($def->key);
            $result[$def->key] = $flag !== null ? (bool) $flag->is_enabled : (bool) $def->is_global_default;
        }

        // Also include any tenant-specific custom approved flags not in definitions table
        foreach ($flags as $key => $flag) {
            if (!array_key_exists($key, $result)) {
                $result[$key] = (bool) $flag->is_enabled;
            }
        }

        return $result;
    }

    /**
     * Enable or disable a feature for a single vendor tenant with full audit logging.
     */
    public function setFlag(
        string $tenantId,
        string $featureKey,
        bool $enabled,
        string $actorId,
        ?string $sourceRequestId = null,
        ?string $notes = null,
        ?string $ip = null
    ): TenantFeatureFlag {
        $now = Carbon::now('UTC');

        $existing = TenantFeatureFlag::withoutTenantScope()
            ->where('tenant_id', $tenantId)
            ->where('feature_key', $featureKey)
            ->first();

        $before = $existing ? [
            'is_enabled' => (bool) $existing->is_enabled,
            'notes' => $existing->notes,
        ] : null;

        if (!$existing) {
            $existing = new TenantFeatureFlag([
                'tenant_id' => $tenantId,
                'feature_key' => $featureKey,
            ]);
        }

        $existing->is_enabled = $enabled;
        if ($enabled) {
            $existing->enabled_by = $actorId;
            $existing->enabled_at = $now;
        } else {
            $existing->disabled_by = $actorId;
            $existing->disabled_at = $now;
        }
        if ($sourceRequestId !== null) {
            $existing->source_request_id = $sourceRequestId;
        }
        if ($notes !== null) {
            $existing->notes = $notes;
        }
        $existing->save();

        FeatureAuditLog::create([
            'tenant_id' => $tenantId,
            'feature_key' => $featureKey,
            'request_id' => $sourceRequestId,
            'actor_id' => $actorId,
            'action' => $enabled ? 'activated' : 'deactivated',
            'before_state' => $before,
            'after_state' => [
                'is_enabled' => $enabled,
                'notes' => $existing->notes,
            ],
            'ip' => $ip,
            'created_at' => $now,
        ]);

        return $existing;
    }

    public function logAction(
        string $tenantId,
        string $featureKey,
        string $action,
        ?string $actorId,
        ?string $requestId = null,
        ?array $before = null,
        ?array $after = null,
        ?string $ip = null
    ): FeatureAuditLog {
        return FeatureAuditLog::create([
            'tenant_id' => $tenantId,
            'feature_key' => $featureKey,
            'request_id' => $requestId,
            'actor_id' => $actorId,
            'action' => $action,
            'before_state' => $before,
            'after_state' => $after,
            'ip' => $ip,
            'created_at' => Carbon::now('UTC'),
        ]);
    }
}
