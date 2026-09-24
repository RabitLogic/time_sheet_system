using KMH.RecordSheets.Models;

namespace KMH.RecordSheets.Data;

public sealed class SettingsRepository
{
    readonly AppDatabase _database;
    AppSettings? _cached;

    public SettingsRepository(AppDatabase database) => _database = database;

    /// <summary>返回副本，调用方改动不会污染缓存。</summary>
    public async Task<AppSettings> GetAsync()
    {
        if (_cached is not null)
        {
            return _cached.Clone();
        }

        var connection = await _database.GetConnectionAsync();
        var settings = await connection.Table<AppSettings>().FirstOrDefaultAsync();
        if (settings is null)
        {
            settings = new AppSettings();
            await connection.InsertAsync(settings);
        }

        _cached = settings;
        return settings.Clone();
    }

    public async Task SaveAsync(AppSettings settings)
    {
        settings.Id = AppSettings.SingletonId;

        var connection = await _database.GetConnectionAsync();
        await connection.InsertOrReplaceAsync(settings);

        _cached = settings.Clone();
    }
}
