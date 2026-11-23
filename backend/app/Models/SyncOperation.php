<?php

namespace App\Models;

use App\Models\Traits\HasBinaryUuid;
use Illuminate\Database\Eloquent\Model;

class SyncOperation extends Model
{
    use HasBinaryUuid;

    protected $connection = 'fy';
    public $incrementing = false;
    public $timestamps = false;
    protected $primaryKey = 'op_id';
    protected $keyType = 'string';

    protected $fillable = [
        'op_id',
        'tenant_id',
        'booking_id',
        'op_type',
        'result',
        'response',
        'created_at',
    ];

    protected $casts = [
        'response' => 'array',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
    ];
}
