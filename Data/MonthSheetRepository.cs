using KMH.RecordSheets.Models;

namespace KMH.RecordSheets.Data;

/// <summary>月度工时表的读写，表头与每天的记录分两张表。</summary>
public sealed class MonthSheetRepository
{
    readonly AppDatabase _database;

    public MonthSheetRepository(AppDatabase database) => _database = database;

    public async Task<MonthSheet> GetOrCreateSheetAsync(int year, int month)
    {
        var connection = await _database.GetConnectionAsync();
        var sheet = await connection.Table<MonthSheet>()
            .Where(s => s.Year == year && s.Month == month)
            .FirstOrDefaultAsync();

        if (sheet is not null)
        {
            Normalize(sheet);
            return sheet;
        }

        // 新月份沿用上个月的表头（姓名/项目/工价等），没有历史就按模板默认值
        var previous = await GetPreviousSheetAsync(year, month);
        sheet = previous?.Clone() ?? new MonthSheet();
        sheet.Id = 0;
        sheet.Year = year;
        sheet.Month = month;
        sheet.UpdatedAt = DateTime.Now;
        Normalize(sheet);
        await connection.InsertAsync(sheet);
        return sheet;
    }

    /// <summary>旧数据的日薪列是 0，补上默认值。</summary>
    static void Normalize(MonthSheet sheet)
    {
        if (sheet.DailyRate <= 0)
        {
            sheet.DailyRate = MonthSheet.DefaultDailyRate;
        }
    }

    public async Task SaveSheetAsync(MonthSheet sheet)
    {
        sheet.UpdatedAt = DateTime.Now;
        var connection = await _database.GetConnectionAsync();
        await connection.UpdateAsync(sheet);
    }

    public async Task<List<WorkDay>> GetDaysAsync(int year, int month)
    {
        var connection = await _database.GetConnectionAsync();
        return await connection.Table<WorkDay>()
            .Where(d => d.Year == year && d.Month == month)
            .OrderBy(d => d.Day)
            .ToListAsync();
    }

    /// <summary>整月覆盖写入，只有填了时间的日子才落库。</summary>
    public async Task SaveDaysAsync(int year, int month, IEnumerable<WorkDay> days)
    {
        var connection = await _database.GetConnectionAsync();
        await connection.RunInTransactionAsync(transaction =>
        {
            transaction.Execute("DELETE FROM WorkDays WHERE Year = ? AND Month = ?", year, month);

            foreach (var day in days.Where(d => d.HasRecord))
            {
                day.Id = 0;
                day.Year = year;
                day.Month = month;
                transaction.Insert(day);
            }
        });
    }

    async Task<MonthSheet?> GetPreviousSheetAsync(int year, int month)
    {
        var connection = await _database.GetConnectionAsync();
        var key = year * 100 + month;

        // 表很小，直接取回来比大小
        var all = await connection.Table<MonthSheet>().ToListAsync();
        return all.Where(s => s.Year * 100 + s.Month < key)
            .OrderByDescending(s => s.Year * 100 + s.Month)
            .FirstOrDefault();
    }
}
