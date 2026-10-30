Kind = "service-intentions"
Name = "breachsearch-api"
Sources = [
  { Name = "breachsearch-kibana-client", Action = "allow" },
  { Name = "breachsearch-filebeat", Action = "allow" },
  { Name = "breachsearch-bootstrap", Action = "allow" },
  { Name = "*", Action = "deny" }
]
