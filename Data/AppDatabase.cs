using KMH.RecordSheets.Models;
using Microsoft.Maui.Storage;
using SQLite;

namespace KMH.RecordSheets.Data;

/// <summary>持有 SQLite 连接，首次使用时建表。</summary>
public sealed class AppDatabase
{
    const SQLiteOpenFlags OpenFlags =
        SQLiteOpenFlags.ReadWrite | SQLiteOpenFlags.Create | SQLiteOpenFlags.SharedCache;

    readonly SemaphoreSlim _gate = new(1, 1);
    SQLiteAsyncConnection? _connection;

    public static string DatabasePath => Path.Combine(FileSystem.AppDataDirectory, "recordsheets.db3");

    public async Task<SQLiteAsyncConnection> GetConnectionAsync()
    {
        if (_connection is not null)
        {
            return _connection;
        }

        await _gate.WaitAsync();
        try
        {
            if (_connection is null)
            {
                var connection = new SQLiteAsyncConnection(DatabasePath, OpenFlags);
                await connection.CreateTableAsync<MonthSheet>();
                await connection.CreateTableAsync<WorkDay>();
                await connection.CreateTableAsync<Expense>();
                await connection.CreateTableAsync<AppSettings>();
                _connection = connection;
            }
        }
        finally
        {
            _gate.Release();
        }

        return _connection;
    }
}
