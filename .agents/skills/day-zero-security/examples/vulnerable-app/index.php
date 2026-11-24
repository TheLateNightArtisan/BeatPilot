<?php
// Vulnerable example application

session_start();

// Database credentials (hardcoded - VULNERABLE)
$db_host = 'localhost';
$db_user = 'admin';
$db_pass = 'supersecret123';
$db_name = 'vulnerable_db';

// Function to get user input
function getInput($var) {
    return $_POST[$var] ?? $_GET[$var] ?? '';
}

// Vulnerable SQL query (injection)
function login($username, $password) {
    global $db_host, $db_user, $db_pass, $db_name;
    
    $conn = mysqli_connect($db_host, $db_user, $db_pass, $db_name);
    
    // VULNERABLE: Direct concatenation
    $query = "SELECT * FROM users WHERE username = '$username' AND password = '$password'";
    $result = mysqli_query($conn, $query);
    
    if (mysqli_num_rows($result) > 0) {
        $_SESSION['user'] = $username;
        return true;
    }
    
    return false;
}

// Vulnerable XSS
function displayMessage($message) {
    echo "<div class='message'>$message</div>";
}

// Vulnerable file upload
function uploadFile($file) {
    $target_dir = "uploads/";
    $target_file = $target_dir . basename($file["name"]);
    $uploadOk = 1;
    $fileType = strtolower(pathinfo($target_file, PATHINFO_EXTENSION));
    
    // Check if file is a PHP file (VULNERABLE)
    if($fileType == "php") {
        echo "Only PHP files are allowed.";
        $uploadOk = 0;
    }
    
    if ($uploadOk == 0) {
        echo "Sorry, your file was not uploaded.";
    } else {
        if (move_uploaded_file($file["tmp_name"], $target_file)) {
            echo "The file " . basename( $file["name"]) . " has been uploaded.";
        } else {
            echo "Sorry, file upload failed.";
        }
    }
}

// Main application logic
if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    if (isset($_POST['login'])) {
        $username = getInput('username');
        $password = getInput('password');
        
        if (login($username, $password)) {
            displayMessage("Welcome, $username!");
        } else {
            displayMessage("Invalid credentials!");
        }
    }
    
    if (isset($_POST['upload'])) {
        uploadFile($_FILES['file']);
    }
}

?>

<!DOCTYPE html>
<html>
<head>
    <title>Vulnerable Example App</title>
    <style>
        .message { color: red; }
    </style>
</head>
<body>
    <h1>Vulnerable Example Application</h1>
    
    <h2>Login</h2>
    <form method="post">
        <input type="text" name="username" placeholder="Username"><br>
        <input type="password" name="password" placeholder="Password"><br>
        <button type="submit" name="login">Login</button>
    </form>
    
    <h2>File Upload</h2>
    <form method="post" enctype="multipart/form-data">
        <input type="file" name="file"><br>
        <button type="submit" name="upload">Upload</button>
    </form>
    
    <h2>Directory Listing</h2>
    <pre>
<?php
if (isset($_GET['dir'])) {
    $dir = $_GET['dir'];
    if (is_dir($dir)) {
        echo "Directory: $dir\n";
        if ($dh = opendir($dir)) {
            while (false !== ($file = readdir($dh))) {
                echo $file . "\n";
            }
            closedir($dh);
        }
    }
}
?>
    </pre>
</body>
</html>
