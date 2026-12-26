<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Str;

class FeatureAuditLog extends Model
{
    use BelongsToTenant;

    protected $connection = 'master';
    protected $table = 'feature_audit_logs';
    public $incrementing = false;
    public $timestamps = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'tenant_id',
        'feature_key',
        'request_id',
        'actor_id',
        'action',
        'before_state',
        'after_state',
        'ip',
        'created_at',
    ];

    protected $casts = [
        'before_state' => 'array',
        'after_state' => 'array',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    protected static function booted(): void
    {
        static::creating(function ($model) {
            if (empty($model->id)) {
                $model->id = (string) Str::uuid();
            }
            if (empty($model->created_at)) {
                $model->created_at = now('UTC');
            }
        });
    }
}
