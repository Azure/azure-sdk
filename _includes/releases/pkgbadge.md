{% if include.url != "NA" %}
{% include releases/safeurl.md url=include.url %}
{% if safe_url != "" %}<a href="{{ safe_url }}" target="_blank" class="text-nowrap">{% else %}<span class="text-nowrap">{% endif %}

    {% if include.label == package_label %}
        <button type="button" class="btn btn-primary {% if include.preview == 'true' %}btn-preview{% endif %}" title="{{ item.Package | escape }}">{{ include.label | escape }} <span class="badge {% if include.preview == 'true' %}badge-preview{% endif %}" >{% if item.Support == 'deprecated' %}&lt;= {% endif %}{{ include.version | escape }}</span></button>
    {% else %}
        {{ include.label | escape }}
    {% endif %}

{% if safe_url != "" %}</a>{% else %}</span>{% endif %}
{% endif %}