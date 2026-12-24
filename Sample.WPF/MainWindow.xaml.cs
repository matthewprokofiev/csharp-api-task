using System.Net.Http;
using System.Net.Http.Json;
using System.Windows;

namespace Sample.WPF
{
    public partial class MainWindow : Window
    {
        private readonly HttpClient client = new HttpClient();

        public MainWindow()
        {
            InitializeComponent();
        }

        private async void btnLoad_Click(object sender, RoutedEventArgs e)
        {
            var items = await client.GetFromJsonAsync<List<Item>>("http://localhost:5000/api/items");
            dgItems.ItemsSource = items.Where(i => i.Name.Contains(txtSearch.Text)).ToList();
        }

        private void btnHello_Click(object sender, RoutedEventArgs e)
        {
            MessageBox.Show("Привет, " + txtSearch.Text);
        }
    }

    public class Item
    {
        public int Id { get; set; }
        public string Name { get; set; }
        public decimal Price { get; set; }
    }
}
