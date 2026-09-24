using KMH.RecordSheets.Models;

namespace KMH.RecordSheets.Data;

public sealed class ExpenseRepository
{
    readonly AppDatabase _database;

    public ExpenseRepository(AppDatabase database) => _database = database;

    public async Task<List<Expense>> GetByMonthAsync(int year, int month)
    {
        var connection = await _database.GetConnectionAsync();
        return await connection.Table<Expense>()
            .Where(e => e.Year == year && e.Month == month)
            .OrderBy(e => e.Date)
            .ToListAsync();
    }

    public async Task SaveAsync(Expense expense)
    {
        var connection = await _database.GetConnectionAsync();

        if (expense.Id == 0)
        {
            await connection.InsertAsync(expense);
        }
        else
        {
            await connection.UpdateAsync(expense);
        }
    }

    public async Task DeleteAsync(int id)
    {
        var connection = await _database.GetConnectionAsync();
        await connection.DeleteAsync<Expense>(id);
    }
}
