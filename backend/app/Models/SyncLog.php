<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Illuminate\Database\Eloquent\Model;

class SyncLog extends Model
{
    use BelongsToTenant;

    protected $connection = 'master';
    protected $table = 'sync_logs';
    public $timestamps = false;

    protected $fillable = [
        'tenant_id',
        'user_id',
        'device_uid',
        'op_id',
        'op_type',
        'booking_id',
        'result',
        'error_code',
        'created_at',
    ];

    protected $casts = [
        'created_at' => 'datetime',
    ];
}
