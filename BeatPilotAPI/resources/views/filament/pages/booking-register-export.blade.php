<x-filament-panels::page>
    <div class="space-y-6">
        <div class="rounded-xl border border-gray-200 dark:border-gray-700 bg-white dark:bg-gray-900 p-6 shadow-sm">
            <form wire:submit="downloadRegister" class="space-y-6">
                {{ $this->form }}

                <div class="flex items-center justify-end gap-3 pt-2">
                    <x-filament::button type="submit" icon="heroicon-o-arrow-down-tray" size="lg">
                        Generate &amp; Download Register
                    </x-filament::button>
                </div>
            </form>
        </div>
    </div>
</x-filament-panels::page>
