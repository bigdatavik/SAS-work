"""
Quick test: Can we run notebooks as the current user from Streamlit app?
"""

import streamlit as st
from databricks.sdk import WorkspaceClient
from databricks.sdk.service import jobs
import time

st.title("Test: User Identity Execution")

# Get workspace client (runs as app service principal)
w = WorkspaceClient()

# Get current user info
st.subheader("1. User Detection")
try:
    current_user = w.current_user.me()
    st.success(f"✅ Current user: {current_user.user_name}")
    st.json({
        "user_name": current_user.user_name,
        "display_name": current_user.display_name,
        "active": current_user.active
    })
except Exception as e:
    st.error(f"❌ Could not get user: {e}")
    st.stop()

# Test: Create a simple job
st.subheader("2. Job Creation Test")

test_notebook_path = st.text_input(
    "Test notebook path", 
    value="/Workspace/Shared/sas_conversions/test",
    help="Path to a notebook to test execution"
)

cluster_id = st.text_input(
    "Cluster ID",
    value="0304-162117-qgsi1x04"
)

if st.button("Create & Run Test Job"):
    with st.spinner("Creating job..."):
        try:
            # Try to create job
            job_spec = jobs.CreateJob(
                name=f"[TEST] User Execution - {current_user.user_name}",
                tasks=[
                    jobs.Task(
                        task_key="test_task",
                        notebook_task=jobs.NotebookTask(
                            notebook_path=test_notebook_path,
                            source=jobs.Source.WORKSPACE
                        ),
                        existing_cluster_id=cluster_id
                    )
                ],
                # Try different approaches:
                run_as=jobs.JobRunAs(user_name=current_user.user_name)  # Option 1
            )
            
            created_job = w.jobs.create(**job_spec.as_dict())
            st.success(f"✅ Job created: {created_job.job_id}")
            
            # Try to run it
            st.info("Running job...")
            run = w.jobs.run_now(job_id=created_job.job_id)
            st.success(f"✅ Job started: Run ID {run.run_id}")
            st.markdown(f"[View Run](https://adb-984752964297111.11.azuredatabricks.net/#job/{created_job.job_id}/run/{run.run_id})")
            
            # Wait a bit and check status
            time.sleep(5)
            run_status = w.jobs.get_run(run.run_id)
            
            st.subheader("3. Execution Status")
            st.json({
                "state": str(run_status.state.life_cycle_state),
                "run_as": run_status.creator_user_name,
                "run_url": run_status.run_page_url
            })
            
            # Cleanup
            if st.checkbox("Delete test job after viewing?"):
                w.jobs.delete(created_job.job_id)
                st.success("✅ Test job deleted")
        
        except Exception as e:
            st.error(f"❌ Error: {e}")
            st.exception(e)

st.divider()
st.caption("This test checks if we can create jobs that run as the viewing user from the app")



