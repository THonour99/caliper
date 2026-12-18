# Change impact

Use for shared behavior, configuration, exported formats or dependencies. Skip a repository-wide scan for a contained implementation change with known callers.

Describe the old and new observable behavior. Follow a representative input through the actual entry point, selected implementation and consumer. Check dynamic registration, generated files, build selection and packaged versions where relevant. Include data consumers such as persisted records or wire readers that symbol search misses.

Find the fact the change relies on. For example, when removing a field, show which supported reader can still see the old format. Check both producer and reader if available. Record paths, version constraints, tests and any unavailable downstream consumer. Stop when affected owners and migration or compatibility checks are clear. Empty search results alone do not prove compatibility.
