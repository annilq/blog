"use client";

import { Button, Dropdown, Menu, MenuButton, MenuItem } from "@mui/joy";
import { LogInIcon, LogOutIcon, UserRound } from "lucide-react";
import { signIn, signOut, useSession } from "next-auth/react";
import type { ComponentType, MouseEventHandler, ReactNode } from "react";

// Joy beta 的多态组件签名 + React 19 的 ReactNode 联合会把 Menu/MenuItem 的子元素
// 推导成「过于复杂的联合类型」（TS2590）。运行时组件不变，这里只收窄类型。
const JoyMenu = Menu as ComponentType<{ children?: ReactNode }>;
const JoyMenuItem = MenuItem as ComponentType<{
  children?: ReactNode;
  onClick?: MouseEventHandler;
}>;

export default function SignIn() {
  const session = useSession();
  // React 19 的 ReactNode 联合比 18 更宽，Joy beta 的多态 onClick 直接内联
  // 会推导出过大的联合类型；收窄成 DOM 的 MouseEventHandler 即可。
  const handleSignOut: MouseEventHandler = () => {
    void signOut();
  };

  /*
   * 这几个控件此前都是「只有图标、没有名字」：读屏会播报成「按钮」「按钮」，
   * 用户只能靠图标外形去猜。图标一律 aria-hidden（它是装饰），名字由两种方式之一提供：
   * 有空间的地方给可见文字（菜单项），没空间的地方给 aria-label（顶栏图标）。
   */
  if (session.data?.user) {
    return (
      <Dropdown>
        <MenuButton variant="plain" aria-label="账户菜单">
          <UserRound aria-hidden="true" />
        </MenuButton>
        <JoyMenu>
          <JoyMenuItem onClick={handleSignOut}>
            <LogOutIcon aria-hidden="true" />
            退出登录
          </JoyMenuItem>
        </JoyMenu>
      </Dropdown>
    );
  }
  return (
    <div className="space-y-1">
      <Button onClick={() => signIn("github")} variant="plain" aria-label="使用 GitHub 登录">
        <LogInIcon aria-hidden="true" />
      </Button>
    </div>
  );
}
