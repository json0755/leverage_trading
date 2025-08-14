// SPDX-License-Identifier: MIT
// 开源许可证标识：MIT许可证
pragma solidity ^0.8.0;                                          // 指定Solidity编译器版本

import "lib/openzeppelin-contracts/contracts/token/ERC20/IERC20.sol"; // 导入ERC20接口

// 极简的杠杆 DEX 实现， 完成 TODO 代码部分                          // 合约说明注释
contract SimpleLeverageDEX {                                     // 定义SimpleLeverageDEX合约

    uint public vK;                                               // vAMM恒定乘积K值，用于价格计算
    uint public vETHAmount;                                       // 虚拟ETH储备量
    uint public vUSDCAmount;                                      // 虚拟USDC储备量

    IERC20 public USDC;                                           // USDC代币合约接口，用于保证金和结算

    struct PositionInfo {                                         // 头寸信息结构体
        uint256 margin;                                           // 用户提供的保证金数量（真实USDC）
        uint256 borrowed;                                         // 借入的资金数量（用于杠杆）
        int256 position;                                          // 虚拟ETH持仓数量（正数=做多，负数=做空）
    }
    mapping(address => PositionInfo) public positions;           // 用户地址到头寸信息的映射

    constructor(uint vEth, uint vUSDC) {                          // 构造函数，初始化vAMM参数
        vETHAmount = vEth;                                        // 设置初始虚拟ETH储备量
        vUSDCAmount = vUSDC;                                      // 设置初始虚拟USDC储备量
        vK = vEth * vUSDC;                                        // 计算恒定乘积K值

    }


    // 开启杠杆头寸                                                   // 函数说明：用户开启做多或做空头寸
    function openPosition(uint256 _margin, uint level, bool long) external { // 参数：保证金数量，杠杆倍数，是否做多
        require(positions[msg.sender].position == 0, "Position already open"); // 检查用户是否已有头寸

        PositionInfo storage pos = positions[msg.sender] ;        // 获取用户头寸信息的存储引用

        USDC.transferFrom(msg.sender, address(this), _margin);    // 从用户账户转入保证金到合约
        uint amount = _margin * level;                            // 计算总交易金额（保证金 × 杠杆倍数）
        uint256 borrowAmount = amount - _margin;                  // 计算借入资金数量（总金额 - 保证金）

        pos.margin = _margin;                                     // 记录用户保证金数量
        pos.borrowed = borrowAmount;                              // 记录借入资金数量

        // 在vAMM中执行虚拟交易                                      // 根据做多做空方向执行不同的交易逻辑
        if (long) {                                               // 如果是做多（看涨ETH）
            // 做多：用USDC买入虚拟ETH                               // 做多逻辑说明
            uint256 ethBought = (amount * vETHAmount) / (vUSDCAmount + amount); // 根据AMM公式计算能买入的ETH数量
            vUSDCAmount += amount;                                // 增加虚拟USDC储备量
            vETHAmount -= ethBought;                              // 减少虚拟ETH储备量
            pos.position = int256(ethBought);                     // 记录正数头寸（做多）
        } else {                                                  // 如果是做空（看跌ETH）
            // 做空：卖出虚拟ETH获得USDC                             // 做空逻辑说明
            uint256 ethSold = (amount * vETHAmount) / (vUSDCAmount + amount); // 根据AMM公式计算需要卖出的ETH数量
            vETHAmount += ethSold;                                // 增加虚拟ETH储备量
            vUSDCAmount -= amount;                                // 减少虚拟USDC储备量
            pos.position = -int256(ethSold);                      // 记录负数头寸（做空）
        }
        
    }

    // 关闭头寸并结算, 不考虑协议亏损                                 // 函数说明：用户主动平仓并结算盈亏
    function closePosition() external {                              // 外部函数，只有头寸持有者可调用
        PositionInfo memory pos = positions[msg.sender];             // 获取调用者的头寸信息
        require(pos.position != 0, "No open position");              // 检查用户是否有开放头寸
        
        // 计算当前盈亏                                               // 基于当前vAMM价格计算盈亏
        int256 pnl = calculatePnL(msg.sender);                       // 调用盈亏计算函数
        
        // 执行反向交易平仓                                           // 通过反向交易来平仓
        if (pos.position > 0) {                                      // 如果是做多头寸
            // 平多仓：卖出虚拟ETH                                     // 卖出ETH来平仓
            uint256 ethToSell = uint256(pos.position);               // 获取需要卖出的ETH数量
            uint256 usdcReceived = (ethToSell * vUSDCAmount) / (vETHAmount + ethToSell); // 计算卖出ETH能获得的USDC
            vETHAmount += ethToSell;                                  // 增加虚拟ETH储备量
            vUSDCAmount -= usdcReceived;                              // 减少虚拟USDC储备量
        } else {                                                      // 如果是做空头寸
            // 平空仓：买入虚拟ETH                                     // 买入ETH来平仓
            uint256 ethToBuy = uint256(-pos.position);               // 获取需要买入的ETH数量（取绝对值）
            uint256 usdcPaid = (ethToBuy * vUSDCAmount) / (vETHAmount - ethToBuy); // 计算买入ETH需要支付的USDC
            vETHAmount -= ethToBuy;                                   // 减少虚拟ETH储备量
            vUSDCAmount += usdcPaid;                                  // 增加虚拟USDC储备量
        }
        
        // 结算：返还保证金 + 盈亏                                    // 计算最终应返还给用户的金额
        uint256 finalAmount;                                         // 最终返还金额变量
        if (pnl >= 0) {                                              // 如果有盈利
            finalAmount = pos.margin + uint256(pnl);                 // 保证金 + 盈利
        } else {                                                      // 如果有亏损
            uint256 loss = uint256(-pnl);                            // 将负数盈亏转为正数亏损
            finalAmount = pos.margin > loss ? pos.margin - loss : 0; // 保证金 - 亏损，最小为0
        }
        
        // 清除头寸                                                   // 删除用户头寸记录
        delete positions[msg.sender];                                // 从映射中删除头寸信息
        
        // 转账给用户                                                 // 将结算金额转给用户
        if (finalAmount > 0) {                                       // 如果有金额需要返还
            USDC.transfer(msg.sender, finalAmount);                  // 转账USDC给用户
        }
    }

    // 清算头寸， 清算的逻辑和关闭头寸类似，不过利润由清算用户获取        // 函数说明：第三方清算高风险头寸
    // 注意： 清算人不能是自己，同时设置一个清算条件，例如亏损大于保证金的 80% // 清算规则说明
    function liquidatePosition(address _user) external {             // 参数：被清算用户地址
        require(_user != msg.sender, "Cannot liquidate own position"); // 防止自我清算
        PositionInfo memory position = positions[_user];             // 获取被清算用户的头寸信息
        require(position.position != 0, "No open position");          // 检查用户是否有开放头寸
        
        int256 pnl = calculatePnL(_user);                            // 计算被清算用户的当前盈亏
        
        // 检查清算条件：亏损大于保证金的80%                           // 清算条件检查
        require(pnl < 0, "Position is profitable");                  // 必须是亏损状态才能清算
        uint256 loss = uint256(-pnl);                                // 将负数盈亏转为正数亏损
        require(loss >= (position.margin * 80) / 100, "Position not liquidatable"); // 亏损必须达到保证金的80%
        
        // 执行反向交易平仓                                           // 通过反向交易强制平仓
        if (position.position > 0) {                                 // 如果是做多头寸
            // 平多仓：卖出虚拟ETH                                     // 卖出ETH来平仓
            uint256 ethToSell = uint256(position.position);          // 获取需要卖出的ETH数量
            uint256 usdcReceived = (ethToSell * vUSDCAmount) / (vETHAmount + ethToSell); // 计算卖出ETH能获得的USDC
            vETHAmount += ethToSell;                                  // 增加虚拟ETH储备量
            vUSDCAmount -= usdcReceived;                              // 减少虚拟USDC储备量
        } else {                                                      // 如果是做空头寸
            // 平空仓：买入虚拟ETH                                     // 买入ETH来平仓
            uint256 ethToBuy = uint256(-position.position);          // 获取需要买入的ETH数量（取绝对值）
            uint256 usdcPaid = (ethToBuy * vUSDCAmount) / (vETHAmount - ethToBuy); // 计算买入ETH需要支付的USDC
            vETHAmount -= ethToBuy;                                   // 减少虚拟ETH储备量
            vUSDCAmount += usdcPaid;                                  // 增加虚拟USDC储备量
        }
        
        // 计算清算奖励（5%的保证金）                                 // 清算奖励计算
        uint256 liquidationReward = (position.margin * 5) / 100;     // 清算者获得5%保证金作为奖励
        uint256 remainingMargin = position.margin > liquidationReward ? // 计算剩余保证金
            position.margin - liquidationReward : 0;                 // 保证金 - 清算奖励，最小为0
        
        delete positions[_user];                                     // 删除被清算用户的头寸记录
        
        // 发放清算奖励给清算者                                       // 奖励分配
        if (liquidationReward > 0) {                                 // 如果有清算奖励
            USDC.transfer(msg.sender, liquidationReward);            // 转账奖励给清算者
        }
        
        // 剩余保证金返还给用户                                       // 剩余资金返还
        if (remainingMargin > 0) {                                   // 如果有剩余保证金
            USDC.transfer(_user, remainingMargin);                   // 转账剩余保证金给被清算用户
        }
    }

    // 计算盈亏： 对比当前的仓位和借的 vUSDC                         // 函数说明：计算用户头寸的实时盈亏
    function calculatePnL(address user) public view returns (int256) { // 参数：用户地址，返回：盈亏金额（正数=盈利，负数=亏损）
        PositionInfo memory pos = positions[user];                   // 获取用户头寸信息
        if (pos.position == 0) return 0;                             // 如果没有头寸，返回0
        
        // 计算当前头寸的USDC价值                                     // 基于当前vAMM价格计算头寸价值
        uint256 currentValue;                                        // 当前头寸价值变量
        if (pos.position > 0) {                                      // 如果是做多头寸
            // 做多头寸：计算卖出ETH能获得多少USDC                     // 做多盈亏计算逻辑
            uint256 ethAmount = uint256(pos.position);               // 获取持有的ETH数量
            currentValue = (ethAmount * vUSDCAmount) / (vETHAmount + ethAmount); // 根据AMM公式计算卖出能获得的USDC
        } else {                                                      // 如果是做空头寸
            // 做空头寸：计算买回ETH需要多少USDC                       // 做空盈亏计算逻辑
            uint256 ethAmount = uint256(-pos.position);              // 获取需要买回的ETH数量（取绝对值）
            currentValue = (ethAmount * vUSDCAmount) / (vETHAmount - ethAmount); // 根据AMM公式计算买回需要的USDC
        }
        
        // 盈亏 = 当前价值 - 借入资金                                 // 盈亏计算公式
        if (pos.position > 0) {                                      // 做多头寸盈亏计算
            // 做多：当前价值 - 借入的USDC                             // 做多盈亏 = 卖出收入 - 借入成本
            return int256(currentValue) - int256(pos.borrowed);       // 返回做多盈亏
        } else {                                                      // 做空头寸盈亏计算
            // 做空：借入的USDC - 当前需要的USDC                       // 做空盈亏 = 借入收入 - 买回成本
            return int256(pos.borrowed) - int256(currentValue);       // 返回做空盈亏
        }
    }
}                                                                 // 合约结束