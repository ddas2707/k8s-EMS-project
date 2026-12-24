
const employeeForm = document.getElementById("employeeForm");
const employeeList = document.getElementById("employeeList");
const message = document.getElementById("message");

// Fetch all employees
async function loadEmployees() {
    try {
        const response = await fetch("/api/employees");

        if (!response.ok) {
            throw new Error("Failed to fetch employees");
        }

        const employees = await response.json();

        employeeList.innerHTML = "";

        employees.forEach(employee => {
            const row = document.createElement("tr");

            [
                employee.id,
                employee.name,
                employee.email,
                employee.department
            ].forEach(value => {
                const cell = document.createElement("td");
                cell.textContent = value;
                row.appendChild(cell);
            });

            const actionCell = document.createElement("td");
            const deleteButton = document.createElement("button");

            deleteButton.textContent = "Delete";
            deleteButton.className = "delete-btn";

            deleteButton.addEventListener("click", () => {
                deleteEmployee(employee.id);
            });

            actionCell.appendChild(deleteButton);
            row.appendChild(actionCell);

            employeeList.appendChild(row);
        });

    } catch (error) {
        message.textContent = "Unable to load employees.";
        console.error(error);
    }
}

// Add employee
employeeForm.addEventListener("submit", async (event) => {
    event.preventDefault();

    const employee = {
        name: document.getElementById("name").value,
        email: document.getElementById("email").value,
        department: document.getElementById("department").value
    };

    try {
        const response = await fetch("/api/employees", {
            method: "POST",
            headers: {
                "Content-Type": "application/json"
            },
            body: JSON.stringify(employee)
        });

        const result = await response.json();

        if (!response.ok) {
            throw new Error(result.error || "Failed to add employee");
        }

        employeeForm.reset();
        message.textContent = "Employee added successfully!";
        loadEmployees();

    } catch (error) {
        message.textContent = error.message;
    }
});

// Delete employee
async function deleteEmployee(id) {
    try {
        const response = await fetch(`/api/employees/${id}`, {
            method: "DELETE"
        });

        if (!response.ok) {
            throw new Error("Failed to delete employee");
        }

        message.textContent = "Employee deleted successfully!";
        loadEmployees();

    } catch (error) {
        message.textContent = error.message;
    }
}

// Initial load
loadEmployees();

