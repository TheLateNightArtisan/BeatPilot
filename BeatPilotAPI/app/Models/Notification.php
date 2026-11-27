<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Illuminate\Database\Eloquent\Model;

class Notification extends Model
{
    use BelongsToTenant;

    protected $connection = 'master';
    protected $table = 'notifications';
    public $incrementing = false;
    protected $keyType = 'string';
    public $timestamps = false;

    protected $fillable = [
        'id',
        'tenant_id',
        'type',
        'title',
        'body',
        'data',
        'booking_id',
        'booking_date',
        'audience',
        'created_at',
    ];

    protected $casts = [
        'data' => 'array',
        'created_at' => 'datetime',
        'booking_date' => 'date',
    ];

    public function reads()
    {
        return $this->hasMany(NotificationRead::class, 'notification_id', 'id');
    }
}
