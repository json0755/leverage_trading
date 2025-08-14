# 杠杆DEX项目

基于虚拟自动做市商(vAMM)机制的杠杆去中心化交易所实现。

## 项目包含两个版本

1. **完整版本**: `LeverageDEX.sol` - 功能完整的杠杆DEX实现
2. **简化版本**: `SimpleLeverageDEX.sol` - 极简的杠杆DEX实现，适合学习和理解核心概念

## 项目结构

```
src/
├── vAMM.sol              # 虚拟自动做市商合约（完整版本使用）
├── LeverageDEX.sol        # 完整版杠杆DEX主合约
├── SimpleLeverageDEX.sol  # 简化版杠杆DEX合约
├── MockUSDC.sol          # 模拟USDC代币合约
test/
├── LeverageDEX.t.sol      # 完整版测试文件
├── SimpleLeverageDEX.t.sol # 简化版测试文件
script/
├── Deploy.s.sol           # 完整版部署脚本
├── DeploySimple.s.sol     # 简化版部署脚本
```

## 核心功能

### SimpleLeverageDEX (简化版)

**核心特点**:
- 极简实现，所有逻辑集中在一个合约中
- 内置vAMM机制，无需外部依赖
- 适合学习和理解杠杆DEX的基本原理

**主要功能**:
1. **开仓** (`openPosition`): 开启做多/做空头寸
2. **平仓** (`closePosition`): 关闭头寸并结算盈亏
3. **清算** (`liquidatePosition`): 清算高风险头寸
4. **盈亏计算** (`calculatePnL`): 实时计算头寸盈亏

### LeverageDEX (完整版)

#### 1. 开启杠杆头寸
```solidity
function openPosition(uint256 _margin, uint256 _leverage, bool _isLong) external payable
```
- `_margin`: 保证金数量（ETH）
- `_leverage`: 杠杆倍数（1-10倍）
- `_isLong`: 是否做多（true=做多，false=做空）

#### 2. 关闭头寸
```solidity
function closePosition() external
```
- 关闭当前头寸并结算盈亏
- 自动返还保证金±盈亏

#### 3. 清算头寸
```solidity
function liquidatePosition(address _user) external
```
- 当用户头寸亏损达到80%时可被清算
- 清算者获得5%的清算奖励

## vAMM机制说明

### 虚拟自动做市商（vAMM）
- 使用恒定乘积公式：`x * y = k`
- 不需要真实流动性提供者
- 通过数学公式模拟价格发现
- 交易会影响虚拟储备量，从而改变价格

### 价格计算
- 当前价格 = `quoteAssetReserve / baseAssetReserve`
- 做多交易会推高价格
- 做空交易会压低价格

## 使用方法

### 1. 安装依赖
```bash
forge install
```

### 2. 编译合约
```bash
forge build
```

### 3. 运行测试

**测试简化版**:
```bash
forge test --match-contract SimpleLeverageDEXTest -vv
```

**测试完整版**:
```bash
forge test --match-contract LeverageDEXTest -vv
```

**运行所有测试**:
```bash
forge test -vv
```

### 4. 部署合约

**部署简化版**:
```bash
# 设置环境变量
export PRIVATE_KEY=your_private_key
export RPC_URL=your_rpc_url

# 部署SimpleLeverageDEX
forge script script/DeploySimple.s.sol --rpc-url $RPC_URL --broadcast
```

**部署完整版**:
```bash
# 部署完整版LeverageDEX
forge script script/Deploy.s.sol --rpc-url $RPC_URL --broadcast
```

## 测试用例

- ✅ 开启做多头寸
- ✅ 开启做空头寸  
- ✅ 关闭头寸并结算
- ✅ 清算机制
- ✅ 防止重复开仓
- ✅ 杠杆倍数验证
- ✅ 盈亏计算
- ✅ vAMM价格变动

## 风险参数

- 最大杠杆倍数：10倍
- 清算阈值：80%（亏损达到保证金的80%）
- 清算奖励：5%

## 注意事项

⚠️ **这是一个教育性项目，仅用于理解vAMM和杠杆交易原理，不建议在生产环境中使用。**

### 简化设计
- 不考虑资金费率
- 不考虑协议亏损
- 简化的清算机制
- 固定的风险参数

## 学习要点

### SimpleLeverageDEX 学习重点

1. **vAMM基础概念**: 
   - 虚拟储备池的工作原理
   - 恒定乘积公式 K = vETH × vUSDC
   - 价格计算方式

2. **杠杆交易机制**:
   - 保证金和借贷的关系
   - 做多做空的实现逻辑
   - 头寸管理

3. **风险控制**:
   - 清算条件和触发机制
   - 清算奖励分配
   - 盈亏计算方法

### 完整版 LeverageDEX 学习重点

1. **vAMM机制**：理解虚拟流动性如何工作
2. **杠杆计算**：保证金 × 杠杆倍数 = 名义价值
3. **盈亏计算**：基于开仓价格和当前价格的差异
4. **风险管理**：清算机制防止系统性风险
5. **价格发现**：交易如何影响市场价格

通过这个简单的实现，您可以深入理解杠杆DEX的核心原理和vAMM机制的工作方式。
