<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class FeatureDefinition extends Model
{
    protected $connection = 'master';
    protected $table = 'feature_definitions';
    protected $primaryKey = 'key';
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'key',
        'name',
        'description',
        'category',
        'is_global_default',
        'is_active',
    ];

    protected $casts = [
        'is_global_default' => 'boolean',
        'is_active' => 'boolean',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
    ];
}
