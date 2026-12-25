
async function loadDashboard() {
    try {
        const response = await fetch("/api/employees");

        if (!response.ok) {
            throw new Error("Unable to fetch employees");
        }

        const employees = await response.json();

        // Total employees
        document.getElementById("totalEmployees").textContent =
            employees.length;

        // Unique departments
        const departments = [
            ...new Set(
                employees.map(employee => employee.department)
            )
        ];

        document.getElementById("totalDepartments").textContent =
            departments.length;

        // Display latest employees
        const recentEmployees = document.getElementById("recentEmployees");

        recentEmployees.innerHTML = "";

        employees.slice(-5).reverse().forEach(employee => {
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

            recentEmployees.appendChild(row);
        });

    } catch (error) {
        document.getElementById("dashboardMessage").textContent =
            "Unable to load dashboard information.";

        console.error(error);
    }
}

loadDashboard();

