// 服务包：联系面板的唯一数据源（docs/shop-design.md §7.2）。
// 术语按 GLOSSARY.md：这是「服务包」，不是商品 / 报价单 / 套餐。
// 无表单、无 Lead 表、无价格流程 —— 价格口径只有「面议」。
export interface Service {
  title: string;
  availability: string[];
  priceNote: string;
  email: string;
  wechat: string;
  blurb: string;
}

export const service: Service = {
  title: "联系我",
  availability: ["远程全职", "兼职", "按项目合作"],
  priceNote: "面议",
  email: "anniliuq@gmail.com",
  wechat: "annilq",
  blurb: "擅长 Web 前端，React / RN / Node，也做过 Flutter 与 Python 后端。",
};

export default service;
