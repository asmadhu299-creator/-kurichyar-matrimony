const fs = require("fs");
const files = [
  "lib/core/widgets/auth_wrapper.dart",
  "lib/core/widgets/auth_flow_wrapper.dart",
  "lib/features/auth/login_page.dart",
  "lib/core/services/registration_route_helper.dart",
  "lib/core/widgets/permission_router.dart",
  "lib/features/auth_splash/guest_page.dart",
  "lib/features/auth_splash/widgets/guest_public_hub_tab.dart",
  "lib/features/agent_registration/agent_registration_screen.dart",
  "lib/features/agent_registration/widgets/agent_login_view.dart",
  "lib/features/family_tree/services/family_registration_submit_service.dart",
  "lib/features/family_tree/services/family_user_data_mapper.dart",
  "lib/features/family_tree/controllers/family_tree_controller.dart"
];
files.forEach(f => {
  if (fs.existsSync(f)) {
    let content = fs.readFileSync(f, "utf8");
    fs.writeFileSync(f, content.replace(/\r\n/g, "\n"), "utf8");
    console.log("Normalized:", f);
  }
});
