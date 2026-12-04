enum 60192 "Store Dash. Custody Status"
{
    // InStore = on the shelf (Available); Issued = held by an employee.
    Extensible = true;

    value(0; InStore)
    {
        Caption = 'In Store';
    }
    value(1; Issued)
    {
        Caption = 'Issued';
    }
}
