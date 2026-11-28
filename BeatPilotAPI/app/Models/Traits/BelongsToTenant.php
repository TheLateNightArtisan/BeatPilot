<?php

namespace App\Models\Traits;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\Auth;

trait BelongsToTenant
{
    protected static bool $isResolvingTenantScope = false;

    /**
     * Boot the BelongsToTenant trait for a model.
     */
    protected static function bootBelongsToTenant(): void
    {
        static::addGlobalScope('tenant', function (Builder $builder) {
            if (static::$isResolvingTenantScope) {
                return;
            }

            static::$isResolvingTenantScope = true;

            try {
                if (Auth::hasUser()) {
                    $user = Auth::user();
                    if ($user && $user->tenant_id && !in_array($user->role, ['super_admin', 'admin'], true)) {
                        $builder->where($builder->getModel()->getTable() . '.tenant_id', $user->tenant_id);
                    }
                }
            } finally {
                static::$isResolvingTenantScope = false;
            }
        });

        static::creating(function (Model $model) {
            if (empty($model->tenant_id)) {
                if (Auth::hasUser()) {
                    $user = Auth::user();
                    if ($user && $user->tenant_id) {
                        $model->tenant_id = $user->tenant_id;
                    }
                }
            }
        });
    }

    /**
     * Scope a query to only include records of a given tenant.
     */
    public function scopeForTenant(Builder $query, string $tenantId): Builder
    {
        return $query->withoutGlobalScope('tenant')->where($this->getTable() . '.tenant_id', $tenantId);
    }

    /**
     * Scope a query without tenant scoping.
     */
    public function scopeWithoutTenantScope(Builder $query): Builder
    {
        return $query->withoutGlobalScope('tenant');
    }

    /**
     * Get the tenant (vendor) that owns the model.
     */
    public function tenant(): \Illuminate\Database\Eloquent\Relations\BelongsTo
    {
        return $this->belongsTo(\App\Models\Tenant::class, 'tenant_id');
    }
}
