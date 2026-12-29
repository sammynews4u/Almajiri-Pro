from django.db import migrations

def catalog(apps,schema_editor):
    Billers=apps.get_model('core','Biller')
    for name,category,limit in [
        ('Eko Electricity (EKEDC)','Electricity',50000),('Ikeja Electric (IKEDC)','Electricity',50000),
        ('MTN','Data',20000),('Airtel','Data',20000),('University of Lagos (UNILAG)','School Fees',300000),
        ('Lagos University Teaching Hospital (LUTH)','Hospital',500000),('Ajah Estate Management Ltd','Rent',500000)
    ]:
        Billers.objects.create(name=name,category=category,limit=limit)

class Migration(migrations.Migration):
    dependencies=[('core','0001_initial')]
    operations=[migrations.RunPython(catalog,migrations.RunPython.noop)]
