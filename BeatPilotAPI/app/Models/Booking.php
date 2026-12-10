<?php

namespace App\Models;

use App\Models\Traits\HasBinaryUuid;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Booking extends Model
{
    use HasFactory, HasBinaryUuid;

    protected $connection = 'fy';
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'tenant_id',
        'booking_no',
        'booking_date',
        'beat_id',
        'area_id',
        'party_id',
        'beat_name',
        'area_name',
        'party_name',
        'created_by_user_id',
        'created_by_role',
        'executive_id',
        'status',
        'version',
        'processed_at',
        'processed_by',
        'remarks',
        'cancel_reason',
        'cancelled_at',
        'cancelled_by',
        'device_uid',
        'device_created_at',
        'received_at',
        'flags',
        'item_count',
        'total_qty',
        'collection_amount',
    ];

    protected $casts = [
        'booking_date' => 'date',
        'version' => 'integer',
        'item_count' => 'integer',
        'total_qty' => 'integer',
        'collection_amount' => 'decimal:2',
        'flags' => 'array',
        'processed_at' => 'datetime:Y-m-d H:i:s.u',
        'cancelled_at' => 'datetime:Y-m-d H:i:s.u',
        'device_created_at' => 'datetime:Y-m-d H:i:s.u',
        'received_at' => 'datetime:Y-m-d H:i:s.u',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    public function items()
    {
        return $this->hasMany(BookingItem::class);
    }

    public function events()
    {
        return $this->hasMany(BookingEvent::class);
    }
}
