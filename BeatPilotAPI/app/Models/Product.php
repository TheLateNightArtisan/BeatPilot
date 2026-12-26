<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Str;

class Product extends Model
{
    use HasFactory, SoftDeletes, BelongsToTenant;

    protected $connection = 'master';
    public $incrementing = false;
    protected $keyType = 'string';

    protected $fillable = [
        'id',
        'tenant_id',
        'category_id',
        'name',
        'short_name',
        'sku',
        'report_group_label',
        'variant_label',
        'report_notes',
        'unit',
        'pack_size',
        'secondary_unit',
        'sort_order',
        'is_active',
        'has_bookings',
        'first_booked_at',
    ];

    protected $casts = [
        'pack_size' => 'integer',
        'secondary_unit' => 'string',
        'sort_order' => 'integer',
        'is_active' => 'boolean',
        'has_bookings' => 'boolean',
        'first_booked_at' => 'datetime:Y-m-d H:i:s.u',
        'created_at' => 'datetime:Y-m-d H:i:s.u',
        'updated_at' => 'datetime:Y-m-d H:i:s.u',
        'deleted_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    protected static function booted(): void
    {
        static::creating(function ($model) {
            if (empty($model->id)) {
                $model->id = (string) Str::uuid();
            }
        });
    }

    public function nameHistory()
    {
        return $this->hasMany(ProductNameHistory::class);
    }

    public function category()
    {
        return $this->belongsTo(Category::class, 'category_id');
    }

    public function aliases()
    {
        return $this->hasMany(ProductAlias::class, 'product_id');
    }

    public function isLocked(): bool
    {
        return (bool) $this->has_bookings;
    }
}
