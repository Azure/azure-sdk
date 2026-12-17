{% comment %}
Sets `safe_url` to include.url, HTML-escaped for use in an attribute, when it is an absolute
http(s) URL; otherwise sets it to "" so callers do not emit a link (e.g. javascript: URLs from CSV data).
{% endcomment %}{% assign safe_url_lower = include.url | downcase %}{% assign safe_url_prefix7 = safe_url_lower | slice: 0, 7 %}{% assign safe_url_prefix8 = safe_url_lower | slice: 0, 8 %}{% if safe_url_prefix8 == "https://" or safe_url_prefix7 == "http://" %}{% assign safe_url = include.url | escape_once %}{% else %}{% assign safe_url = "" %}{% endif %}
