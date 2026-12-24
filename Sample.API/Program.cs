using Microsoft.Data.SqlClient;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();
string connectionString = app.Configuration.GetConnectionString("Db");

app.MapGet("/api/items", () =>
{
    var items = new List<Item>();
    using var connection = new SqlConnection(connectionString);
    connection.Open();
    using var command = new SqlCommand("SELECT Id, Name, Price FROM Items", connection);
    using var reader = command.ExecuteReader();
    while (reader.Read())
    {
        items.Add(new Item { Id = reader.GetInt32(0), Name = reader.GetString(1), Price = reader.GetDecimal(2) });
    }
    return items;
});

app.Run();

public class Item
{
    public int Id { get; set; }
    public string Name { get; set; }
    public decimal Price { get; set; }
}
