<?php

namespace App\Filament\Resources\FyDatabases\Pages;

use App\Filament\Resources\FyDatabases\FyDatabaseResource;
use Filament\Actions\CreateAction;
use Filament\Resources\Pages\ListRecords;

class ListFyDatabases extends ListRecords
{
    protected static string $resource = FyDatabaseResource::class;

    protected function getHeaderActions(): array
    {
        return [
            CreateAction::make(),
        ];
    }
}
