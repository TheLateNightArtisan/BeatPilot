<?php

namespace App\Models;

use App\Models\Traits\HasBinaryUuid;
use Illuminate\Database\Eloquent\Model;

class BookingCounter extends Model
{
    use HasBinaryUuid;

    protected $connection = 'fy';
    public $incrementing = false;
    public $timestamps = false;
    protected $primaryKey = 'tenant_id';
    protected $keyType = 'string';

    protected $fillable = [
        'tenant_id',
        'last_no',
    ];

    protected $casts = [
        'last_no' => 'integer',
    ];
}
