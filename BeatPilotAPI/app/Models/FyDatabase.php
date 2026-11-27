<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class FyDatabase extends Model
{
    use HasFactory;

    protected $connection = 'master';
    protected $table = 'fy_databases';

    protected $fillable = [
        'fy_code',
        'db_key',
        'db_name',
        'start_date',
        'end_date',
        'status',
        'writable_until',
        'approx_size_mb',
    ];

    protected $casts = [
        'start_date' => 'date',
        'end_date' => 'date',
        'writable_until' => 'datetime',
        'approx_size_mb' => 'integer',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
    ];
}
