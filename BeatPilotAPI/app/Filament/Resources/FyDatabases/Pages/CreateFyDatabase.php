<?php

namespace App\Filament\Resources\FyDatabases\Pages;

use App\Filament\Resources\FyDatabases\FyDatabaseResource;
use Filament\Resources\Pages\CreateRecord;

class CreateFyDatabase extends CreateRecord
{
    protected static string $resource = FyDatabaseResource::class;

    protected function getRedirectUrl(): string
    {
        return $this->getResource()::getUrl('index');
    }
}
