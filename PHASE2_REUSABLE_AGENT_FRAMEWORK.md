# Phase 2: Reusable Notebook Execution Agent Framework

**Branch:** TBD (create after Phase 1 complete)  
**Date:** December 2025  
**Status:** Future work (after Phase 1 completes)  
**Prerequisite:** Complete NOTEBOOK_AUTO_EXECUTION_PLAN.md first

---

## Overview

Transform the notebook execution feature into a **reusable, packageable agent framework** that can be used across any Databricks project. This agent will:
- Execute notebooks with intelligent error correction
- Work with any LLM provider (Databricks, OpenAI, Anthropic)
- Provide standardized tool interface
- Support custom extensions
- Include observability and logging
- Be pip-installable as a package

---

## Goals

1. **Make it reusable** - Works in any Databricks project, not just SAS converter
2. **Make it extensible** - Users can add custom tools and behaviors
3. **Make it observable** - Track decisions, tool usage, errors
4. **Make it packageable** - Pip install and import
5. **Make it configurable** - YAML/JSON config files

---

## Architecture

### Core Components

```
databricks-notebook-agent/
├── notebook_agent/
│   ├── __init__.py
│   ├── agent.py              # Main agent class
│   ├── tools/
│   │   ├── __init__.py
│   │   ├── execution.py      # run_notebook tool
│   │   ├── analysis.py       # analyze_error tool
│   │   ├── correction.py     # fix_code tool
│   │   └── versioning.py     # save_notebook tool
│   ├── llm/
│   │   ├── __init__.py
│   │   ├── base.py           # LLM interface
│   │   ├── databricks.py     # Databricks FM client
│   │   ├── openai.py         # OpenAI client
│   │   └── anthropic.py      # Claude client
│   ├── strategies/
│   │   ├── __init__.py
│   │   ├── retry.py          # Retry strategies
│   │   └── error_handlers.py # Error handling patterns
│   ├── observability/
│   │   ├── __init__.py
│   │   ├── logging.py        # Structured logging
│   │   ├── metrics.py        # Success/failure metrics
│   │   └── tracing.py        # MLflow integration
│   └── config/
│       ├── __init__.py
│       └── schema.py         # Pydantic config models
├── tests/
│   ├── test_agent.py
│   ├── test_tools.py
│   └── test_integration.py
├── examples/
│   ├── basic_usage.py
│   ├── custom_tools.py
│   └── advanced_config.yaml
├── setup.py
├── pyproject.toml
├── README.md
└── LICENSE
```

---

## Implementation

### 1. Agent Core Class

**File:** `notebook_agent/agent.py`

```python
"""
Intelligent Databricks Notebook Execution Agent
"""
from databricks.sdk import WorkspaceClient
from typing import List, Dict, Optional, Callable
from pydantic import BaseModel
import logging

class AgentConfig(BaseModel):
    """Agent configuration"""
    max_iterations: int = 3
    timeout_per_run: int = 600
    save_versions: bool = True
    retry_strategy: str = "linear"  # linear, exponential
    llm_provider: str = "databricks"
    llm_model: str = "databricks-meta-llama-3-1-70b-instruct"
    llm_temperature: float = 0.1
    instructions_path: Optional[str] = None

class NotebookExecutionAgent:
    """
    Intelligent agent for executing Databricks notebooks with auto-correction
    
    Usage:
        agent = NotebookExecutionAgent(workspace_client, config)
        result = agent.execute(notebook_path, cluster_id)
    """
    
    def __init__(
        self,
        workspace_client: WorkspaceClient,
        config: AgentConfig,
        custom_tools: Optional[Dict[str, Callable]] = None
    ):
        self.w = workspace_client
        self.config = config
        self.logger = self._setup_logging()
        
        # Initialize tools
        from .tools import ExecutionTool, AnalysisTool, CorrectionTool, VersioningTool
        self.tools = {
            'execute': ExecutionTool(workspace_client),
            'analyze': AnalysisTool(workspace_client),
            'correct': CorrectionTool(self._get_llm_client()),
            'version': VersioningTool(workspace_client)
        }
        
        # Add custom tools if provided
        if custom_tools:
            self.tools.update(custom_tools)
        
        # Load instructions
        self.instructions = self._load_instructions()
        
        # Initialize metrics
        self.metrics = {
            'total_executions': 0,
            'successful_executions': 0,
            'failed_executions': 0,
            'total_corrections': 0
        }
    
    def execute(
        self,
        notebook_path: str,
        cluster_id: str,
        parameters: Optional[Dict] = None
    ) -> Dict:
        """
        Execute notebook with intelligent error correction
        
        Args:
            notebook_path: Path to notebook in workspace
            cluster_id: Cluster to run on
            parameters: Optional notebook parameters
            
        Returns:
            Dict with execution results and metadata
        """
        self.logger.info(f"Starting execution: {notebook_path}")
        self.metrics['total_executions'] += 1
        
        attempts = []
        current_path = notebook_path
        
        for iteration in range(1, self.config.max_iterations + 1):
            self.logger.info(f"Attempt {iteration}/{self.config.max_iterations}")
            
            # Tool 1: Execute notebook
            result = self.tools['execute'].run(
                notebook_path=current_path,
                cluster_id=cluster_id,
                parameters=parameters,
                timeout=self.config.timeout_per_run
            )
            
            # Record attempt
            attempt = {
                'iteration': iteration,
                'notebook_path': current_path,
                'success': result['success'],
                'duration_ms': result.get('duration_ms', 0),
                'run_url': result.get('run_url')
            }
            
            if result['success']:
                # Success!
                self.logger.info(f"Execution successful on attempt {iteration}")
                attempt['status'] = 'success'
                attempts.append(attempt)
                
                self.metrics['successful_executions'] += 1
                
                return {
                    'success': True,
                    'final_notebook': current_path,
                    'total_attempts': iteration,
                    'attempts': attempts,
                    'metrics': self.metrics
                }
            
            # Failed - analyze and correct
            self.logger.warning(f"Attempt {iteration} failed")
            
            # Tool 2: Analyze error
            error_analysis = self.tools['analyze'].run(result['run_id'])
            attempt['error'] = error_analysis['error_message']
            attempt['error_type'] = error_analysis.get('error_type', 'unknown')
            
            if iteration < self.config.max_iterations:
                # Tool 3: Correct code
                self.logger.info("Attempting auto-correction with LLM")
                
                notebook_content = self._read_notebook(current_path)
                
                corrected_code = self.tools['correct'].run(
                    code=notebook_content,
                    error=error_analysis['error_message'],
                    instructions=self.instructions,
                    error_type=error_analysis.get('error_type')
                )
                
                # Tool 4: Save versioned notebook
                current_path = self.tools['version'].run(
                    original_path=notebook_path,
                    content=corrected_code,
                    version=iteration
                )
                
                attempt['correction_applied'] = True
                attempt['corrected_notebook'] = current_path
                self.metrics['total_corrections'] += 1
            
            attempt['status'] = 'failed'
            attempts.append(attempt)
        
        # All attempts failed
        self.logger.error(f"Execution failed after {self.config.max_iterations} attempts")
        self.metrics['failed_executions'] += 1
        
        return {
            'success': False,
            'final_notebook': current_path,
            'total_attempts': self.config.max_iterations,
            'attempts': attempts,
            'metrics': self.metrics
        }
    
    def add_tool(self, name: str, tool: Callable):
        """Add custom tool to agent"""
        self.tools[name] = tool
        self.logger.info(f"Added custom tool: {name}")
    
    def _get_llm_client(self):
        """Initialize LLM client based on config"""
        from .llm import get_llm_client
        return get_llm_client(
            provider=self.config.llm_provider,
            model=self.config.llm_model,
            temperature=self.config.llm_temperature
        )
    
    def _load_instructions(self) -> str:
        """Load custom instructions if provided"""
        if not self.config.instructions_path:
            return ""
        
        try:
            with open(self.config.instructions_path, 'r') as f:
                return f.read()
        except Exception as e:
            self.logger.warning(f"Could not load instructions: {e}")
            return ""
    
    def _read_notebook(self, path: str) -> str:
        """Read notebook content from workspace"""
        import base64
        from databricks.sdk.service.workspace import ExportFormat
        
        obj = self.w.workspace.export(path, format=ExportFormat.SOURCE)
        return base64.b64decode(obj.content).decode('utf-8')
    
    def _setup_logging(self):
        """Setup structured logging"""
        logger = logging.getLogger('notebook_agent')
        logger.setLevel(logging.INFO)
        return logger
```

### 2. Tool Interface

**File:** `notebook_agent/tools/base.py`

```python
"""Base tool interface"""
from abc import ABC, abstractmethod
from typing import Dict, Any

class Tool(ABC):
    """Base class for agent tools"""
    
    @abstractmethod
    def run(self, **kwargs) -> Dict[str, Any]:
        """Execute tool with given parameters"""
        pass
    
    @property
    @abstractmethod
    def name(self) -> str:
        """Tool name"""
        pass
    
    @property
    @abstractmethod
    def description(self) -> str:
        """Tool description for LLM"""
        pass
```

### 3. Execution Tool

**File:** `notebook_agent/tools/execution.py`

```python
"""Tool for executing notebooks"""
from .base import Tool
from databricks.sdk import WorkspaceClient
from databricks.sdk.service import jobs
import time

class ExecutionTool(Tool):
    """Execute Databricks notebook"""
    
    def __init__(self, workspace_client: WorkspaceClient):
        self.w = workspace_client
    
    @property
    def name(self) -> str:
        return "execute_notebook"
    
    @property
    def description(self) -> str:
        return "Execute a Databricks notebook and return results"
    
    def run(
        self,
        notebook_path: str,
        cluster_id: str,
        parameters: dict = None,
        timeout: int = 600
    ) -> dict:
        """Execute notebook and wait for completion"""
        
        # Create one-time job
        job = self.w.jobs.create(
            name=f"[Agent] {notebook_path.split('/')[-1]}",
            tasks=[
                jobs.Task(
                    task_key="execute",
                    notebook_task=jobs.NotebookTask(
                        notebook_path=notebook_path,
                        source=jobs.Source.WORKSPACE,
                        base_parameters=parameters or {}
                    ),
                    existing_cluster_id=cluster_id
                )
            ]
        )
        
        # Run job
        run = self.w.jobs.run_now(job_id=job.job_id)
        
        # Wait for completion
        start = time.time()
        while time.time() - start < timeout:
            run_status = self.w.jobs.get_run(run.run_id)
            state = run_status.state.life_cycle_state
            
            if state == jobs.RunLifeCycleState.TERMINATED:
                result_state = run_status.state.result_state
                
                # Cleanup job
                self.w.jobs.delete(job.job_id)
                
                return {
                    'success': result_state == jobs.RunResultState.SUCCESS,
                    'run_id': run.run_id,
                    'run_url': run_status.run_page_url,
                    'duration_ms': run_status.execution_duration or 0,
                    'state_message': run_status.state.state_message
                }
            
            time.sleep(5)
        
        # Timeout
        self.w.jobs.delete(job.job_id)
        return {'success': False, 'error': 'Timeout'}
```

### 4. Configuration Support

**File:** `notebook_agent/config/loader.py`

```python
"""Configuration loading from YAML/JSON"""
import yaml
import json
from pathlib import Path
from ..agent import AgentConfig

def load_config(path: str) -> AgentConfig:
    """Load agent config from file"""
    path = Path(path)
    
    if path.suffix == '.yaml' or path.suffix == '.yml':
        with open(path) as f:
            data = yaml.safe_load(f)
    elif path.suffix == '.json':
        with open(path) as f:
            data = json.load(f)
    else:
        raise ValueError(f"Unsupported config format: {path.suffix}")
    
    return AgentConfig(**data.get('agent', {}))
```

### 5. Example Usage

**File:** `examples/basic_usage.py`

```python
"""Basic usage example"""
from databricks.sdk import WorkspaceClient
from notebook_agent import NotebookExecutionAgent, AgentConfig

# Initialize
w = WorkspaceClient()

config = AgentConfig(
    max_iterations=3,
    llm_provider="databricks",
    llm_model="databricks-meta-llama-3-1-70b-instruct",
    instructions_path="custom_instructions.md"
)

agent = NotebookExecutionAgent(w, config)

# Execute with auto-correction
result = agent.execute(
    notebook_path="/Workspace/Shared/my_notebook",
    cluster_id="0304-162117-xxx"
)

if result['success']:
    print(f"✅ Success after {result['total_attempts']} attempts")
    print(f"Final notebook: {result['final_notebook']}")
else:
    print(f"❌ Failed after {result['total_attempts']} attempts")

# View attempt history
for attempt in result['attempts']:
    print(f"Attempt {attempt['iteration']}: {attempt['status']}")
```

### 6. Package Setup

**File:** `setup.py`

```python
from setuptools import setup, find_packages

setup(
    name="databricks-notebook-agent",
    version="0.1.0",
    description="Intelligent Databricks notebook execution with auto-correction",
    author="Your Name",
    packages=find_packages(),
    install_requires=[
        "databricks-sdk>=0.20.0",
        "pydantic>=2.0.0",
        "pyyaml>=6.0",
    ],
    extras_require={
        "dev": ["pytest", "black", "mypy"],
        "openai": ["openai>=1.0.0"],
        "anthropic": ["anthropic>=0.7.0"],
    },
    python_requires=">=3.9",
    classifiers=[
        "Development Status :: 3 - Alpha",
        "Intended Audience :: Developers",
        "Topic :: Software Development :: Libraries",
        "Programming Language :: Python :: 3.9",
        "Programming Language :: Python :: 3.10",
        "Programming Language :: Python :: 3.11",
    ],
)
```

---

## Integration with Phase 1

**In Phase 1 Streamlit App:**

```python
# Replace custom NotebookExecutor with packaged agent

from notebook_agent import NotebookExecutionAgent, AgentConfig

# In app
config = AgentConfig(
    max_iterations=3,
    llm_provider="databricks",
    instructions_path="config/.assistant_instructions.md"
)

agent = NotebookExecutionAgent(w, config)

# Execute (same interface!)
result = agent.execute(notebook_path, cluster_id)
```

---

## Features to Add

### 1. Observability with MLflow

```python
import mlflow

class NotebookExecutionAgent:
    def execute(self, ...):
        with mlflow.start_run(run_name=f"notebook_execution_{timestamp}"):
            mlflow.log_param("notebook_path", notebook_path)
            mlflow.log_param("max_iterations", self.config.max_iterations)
            
            for iteration in range(...):
                mlflow.log_metric("attempt", iteration)
                result = self.tools['execute'].run(...)
                
                if result['success']:
                    mlflow.log_metric("success", 1)
                    break
                else:
                    mlflow.log_metric("error_count", iteration)
            
            mlflow.log_artifact(final_notebook_path)
```

### 2. Custom Error Handlers

```python
# User can register custom error handlers
agent.register_error_handler(
    error_pattern=r"NameError: name '(\w+)' is not defined",
    handler=lambda match: f"Add import: from pyspark.sql import {match.group(1)}"
)
```

### 3. Notification Hooks

```python
# User can add notifications
def slack_notify(result):
    slack.post(f"Notebook execution: {result['status']}")

agent.on_complete(slack_notify)
agent.on_error(slack_notify)
```

### 4. Retry Strategies

```python
from notebook_agent.strategies import ExponentialBackoff

config = AgentConfig(
    retry_strategy=ExponentialBackoff(
        initial_delay=5,
        max_delay=60,
        multiplier=2
    )
)
```

---

## Testing Strategy

### Unit Tests
```python
def test_execution_tool():
    tool = ExecutionTool(mock_workspace_client)
    result = tool.run(notebook_path="/test", cluster_id="xxx")
    assert result['success']

def test_correction_tool():
    tool = CorrectionTool(mock_llm_client)
    fixed = tool.run(code="...", error="NameError: Window")
    assert "from pyspark.sql import Window" in fixed
```

### Integration Tests
```python
def test_end_to_end(test_workspace):
    agent = NotebookExecutionAgent(test_workspace, test_config)
    result = agent.execute(test_notebook, test_cluster)
    assert result['success']
    assert result['total_attempts'] <= 3
```

---

## Documentation

### README.md Structure
1. Installation
2. Quick Start
3. Configuration
4. Advanced Usage
5. Custom Tools
6. API Reference
7. Contributing

### Docs Site (Sphinx)
- Full API documentation
- Tutorials
- Examples
- Best practices

---

## Deployment

### PyPI Package
```bash
pip install databricks-notebook-agent
```

### GitHub Repository
```
https://github.com/yourusername/databricks-notebook-agent
```

### Documentation Site
```
https://databricks-notebook-agent.readthedocs.io
```

---

## Timeline

**Week 1: Core Agent**
- [ ] Implement agent core class
- [ ] Build tool interface
- [ ] Create execution, analysis, correction, versioning tools

**Week 2: LLM Support**
- [ ] Add Databricks FM client
- [ ] Add OpenAI client
- [ ] Add Anthropic client
- [ ] Test with different models

**Week 3: Observability**
- [ ] Add structured logging
- [ ] Integrate MLflow tracking
- [ ] Add metrics collection
- [ ] Build monitoring dashboard

**Week 4: Packaging**
- [ ] Setup setup.py / pyproject.toml
- [ ] Write tests (>80% coverage)
- [ ] Create documentation
- [ ] Publish to PyPI

**Week 5: Integration**
- [ ] Integrate into Phase 1 app
- [ ] Test end-to-end
- [ ] Gather feedback
- [ ] Iterate

---

## Success Criteria

✅ **Functionality**
- Executes notebooks with auto-correction
- Supports multiple LLM providers
- Configurable via YAML/JSON
- Extensible with custom tools

✅ **Quality**
- >80% test coverage
- Type hints throughout
- Comprehensive documentation
- Clean API design

✅ **Usability**
- Simple pip install
- Works out of box
- Easy to configure
- Clear error messages

✅ **Adoption**
- Used in 3+ projects
- 50+ GitHub stars
- Active contributors
- Positive feedback

---

## Next Steps (After This Plan)

1. Complete Phase 1 (simple implementation)
2. Use in production for 1-2 weeks
3. Gather learnings and edge cases
4. Start Phase 2 implementation
5. Refactor Phase 1 to use Phase 2 package

---

**This is the future!** 🚀

After Phase 1 proves the concept, Phase 2 makes it reusable for everyone.



