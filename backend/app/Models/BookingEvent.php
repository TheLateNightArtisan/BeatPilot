<?php

namespace App\Models;

use App\Models\Traits\HasBinaryUuid;
use Illuminate\Database\Eloquent\Model;

class BookingEvent extends Model
{
    use HasBinaryUuid;

    protected $connection = 'fy';
    public $timestamps = false;

    protected $fillable = [
        'booking_id',
        'tenant_id',
        'event_type',
        'actor_user_id',
        'actor_role',
        'version_after',
        'changes',
        'device_time',
        'created_at',
    ];

    protected $casts = [
        'version_after' => 'integer',
        'changes' => 'array',
        'device_time' => 'datetime:Y-m-d H:i:s.u',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    public function booking()
    {
        return $this->belongsTo(Booking::class);
    }
}
