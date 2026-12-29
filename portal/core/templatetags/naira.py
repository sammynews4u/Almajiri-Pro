from django import template

register = template.Library()


@register.filter
def ng(value):
    return f"₦{value:,}"
