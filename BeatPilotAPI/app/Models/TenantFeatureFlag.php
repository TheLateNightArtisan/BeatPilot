<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

class TenantFeatureFlag extends Model
{
    use BelongsToTenant;

    protected $connection = 'master';
    protected $table = 'tenant_feature_flags';
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'tenant_id',
        'feature_key',
        'is_enabled',
        'enabled_by',
        'enabled_at',
        'disabled_by',
        'disabled_at',
        'source_request_id',
        'notes',
    ];

    protected $casts = [
        'is_enabled' => 'boolean',
        'enabled_at' => 'datetime:Y-m-d H:i:s.u',
        'disabled_at' => 'datetime:Y-m-d H:i:s.u',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    protected static function booted(): void
    {
        static::creating(function ($model) {
            if (empty($model->id)) {
                $model->id = (string) Str::uuid();
            }
        });
    }

    public function tenant()
    {
        return $this->belongsTo(Tenant::class);
    }

    public function definition()
    {
        return $this->belongsTo(FeatureDefinition::class, 'feature_key', 'key');
    }
}
