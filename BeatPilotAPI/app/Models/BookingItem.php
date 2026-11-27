<?php

namespace App\Models;

use App\Models\Traits\HasBinaryUuid;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class BookingItem extends Model
{
    use HasFactory, HasBinaryUuid;

    protected $connection = 'fy';
    public $timestamps = false;
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'booking_id',
        'tenant_id',
        'product_id',
        'product_name_snapshot',
        'unit_snapshot',
        'quantity',
        'line_no',
    ];

    protected $casts = [
        'quantity' => 'integer',
        'line_no' => 'integer',
    ];

    public function booking()
    {
        return $this->belongsTo(Booking::class);
    }
}
