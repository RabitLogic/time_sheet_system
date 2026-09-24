using KMH.RecordSheets.Services;
using KMH.RecordSheets.Views;

namespace KMH.RecordSheets;

public partial class AppShell : Shell
{
	public AppShell()
	{
		InitializeComponent();

		Routing.RegisterRoute(Routes.Settings, typeof(SettingsPage));
	}
}
