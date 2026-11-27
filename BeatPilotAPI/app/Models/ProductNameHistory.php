<?php

namespace App\Models;

use App\Models\Traits\BelongsToTenant;
use Illuminate\Database\Eloquent\Model;

class ProductNameHistory extends Model
{
    use BelongsToTenant;

    protected $connection = 'master';
    public $timestamps = false;
    protected $table = 'product_name_history';

    protected $fillable = [
        'tenant_id',
        'product_id',
        'old_name',
        'new_name',
        'changed_by',
        'changed_at',
    ];

    protected $casts = [
        'changed_at' => 'datetime:Y-m-d H:i:s.u',
    ];

    public function product()
    {
        return $this->belongsTo(Product::class);
    }
}
