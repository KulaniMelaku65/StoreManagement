enum 60191 "Store Dash. Category"
{
    // Asset = tagged units on the Asset Register (Fixed Asset lines);
    // Inventory = consumables on the Inventory Register (Item lines).
    Extensible = true;

    value(0; Asset)
    {
        Caption = 'Asset';
    }
    value(1; Inventory)
    {
        Caption = 'Inventory';
    }
}
