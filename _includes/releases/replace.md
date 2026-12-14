{% if item.Replace != "" and item.Replace != "NA" %}
    <div class="replacement"><small>Replaced By:
    {% assign replaceItems = item.Replace | split: "," %}
    <ul>
    {% for replaceItem in replaceItems %}
        {% assign replaceItemS = replaceItem | strip %}
        {% assign package_root_url = package_root_url_template | replace: 'item.GroupId/item.Package', replaceItemS | replace: 'item.Package', replaceItemS %}
        {% include releases/safeurl.md url=package_root_url %}
        <li>{% if safe_url != "" %}<a href="{{ safe_url }}">{{ replaceItemS | escape }}</a>{% else %}{{ replaceItemS | escape }}{% endif %}</li>
    {% endfor %}
    </ul>
    {% if item.ReplaceGuide != "" and item.ReplaceGuide != "NA" %}
    {% include releases/safeurl.md url=item.ReplaceGuide %}
    See {% if safe_url != "" %}<a href="{{ safe_url }}">migration guide</a>{% else %}migration guide{% endif %}.
    {% endif %}
    </small>
    </div>
{% endif %}
