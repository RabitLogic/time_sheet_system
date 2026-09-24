using KMH.RecordSheets.Data;
using KMH.RecordSheets.ViewModels;
using KMH.RecordSheets.Views;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
#if MAUI_DEVFLOW
using Microsoft.Maui.DevFlow.Agent;
#endif

namespace KMH.RecordSheets;

public static class MauiProgram
{
	public static MauiApp CreateMauiApp()
	{
		var builder = MauiApp.CreateBuilder();
		builder
			.UseMauiApp<App>()
			.ConfigureFonts(fonts =>
			{
				fonts.AddFont("OpenSans-Regular.ttf", "OpenSansRegular");
				fonts.AddFont("OpenSans-Semibold.ttf", "OpenSansSemibold");
			});

		builder.Services.AddSingleton<AppDatabase>();
		builder.Services.AddSingleton<MonthSheetRepository>();
		builder.Services.AddSingleton<ExpenseRepository>();
		builder.Services.AddSingleton<SettingsRepository>();

		builder.Services.AddTransient<MonthSheetViewModel>();
		builder.Services.AddTransient<SettingsViewModel>();

		builder.Services.AddTransient<SheetPage>();
		builder.Services.AddTransient<SettingsPage>();

#if MAUI_DEVFLOW
		builder.AddMauiDevFlowAgent();
#endif

#if DEBUG
		builder.Logging.AddDebug();
#endif

		var app = builder.Build();
		ServiceHelper.Initialize(app.Services);

		return app;
	}
}
