<?php

namespace App\Policies;

use App\Models\Product;
use App\Models\User;

class ProductPolicy
{
    public function viewAny(User $user): bool
    {
        return in_array($user->role, ['super_admin', 'admin', 'manager'], true);
    }

    public function view(User $user, Product $product): bool
    {
        if ($user->isSuperAdmin()) {
            return true;
        }
        return $user->tenant_id === $product->tenant_id;
    }

    public function create(User $user): bool
    {
        return in_array($user->role, ['super_admin', 'admin', 'manager'], true);
    }

    public function update(User $user, Product $product): bool
    {
        if ($user->isSuperAdmin()) {
            return true;
        }
        return $user->tenant_id === $product->tenant_id;
    }

    public function delete(User $user, Product $product): bool
    {
        // Enforce MST-07: once any booking line exists, product cannot be deleted
        if ($product->has_bookings) {
            return false;
        }

        if ($user->isSuperAdmin()) {
            return true;
        }

        return $user->tenant_id === $product->tenant_id;
    }
}
