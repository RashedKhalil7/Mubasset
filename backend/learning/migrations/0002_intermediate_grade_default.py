from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [("learning", "0001_initial")]

    operations = [
        migrations.AlterField(
            model_name="book",
            name="grade",
            field=models.CharField(default="الثالث المتوسط", max_length=100),
        ),
    ]
