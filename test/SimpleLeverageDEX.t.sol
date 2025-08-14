// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "forge-std/Test.sol";
import "../src/SimpleLeverageDEX.sol";
import "../src/MockUSDC.sol";

contract SimpleLeverageDEXTest is Test {
    SimpleLeverageDEX public dex;
    MockUSDC public usdc;
    
    address public user1 = address(0x123);
    address public user2 = address(0x456);
    address public liquidator = address(0x789);
    
    uint256 public constant INITIAL_VETH = 1000 * 1e18;  // 1000 ETH
    uint256 public constant INITIAL_VUSDC = 2000000 * 1e6; // 2,000,000 USDC (价格 = 2000 USDC/ETH)
    
    function setUp() public {
        // 部署合约
        usdc = new MockUSDC();
        dex = new SimpleLeverageDEX(INITIAL_VETH, INITIAL_VUSDC);
        
        // 设置USDC地址
        vm.store(address(dex), bytes32(uint256(3)), bytes32(uint256(uint160(address(usdc)))));
        
        // 给测试账户分配USDC
        usdc.mint(user1, 10000 * 1e6); // 10,000 USDC
        usdc.mint(user2, 10000 * 1e6); // 10,000 USDC
        usdc.mint(liquidator, 10000 * 1e6); // 10,000 USDC
        
        // 给DEX合约分配足够的USDC用于结算
        usdc.mint(address(dex), 1000000 * 1e6); // 1,000,000 USDC
    }
    
    function testOpenLongPosition() public {
        vm.startPrank(user1);
        
        uint256 margin = 1000 * 1e6; // 1000 USDC
        uint256 leverage = 5;
        
        // 授权DEX使用USDC
        usdc.approve(address(dex), margin);
        
        // 开启做多头寸
        dex.openPosition(margin, leverage, true);
        
        // 检查头寸信息
        (uint256 posMargin, uint256 borrowed, int256 position) = dex.positions(user1);
        
        assertEq(posMargin, margin);
        assertEq(borrowed, margin * (leverage - 1)); // 4000 USDC
        assertGt(position, 0); // 应该是正数（做多）
        
        console.log("Position size:", uint256(position));
        console.log("Borrowed:", borrowed);
        
        vm.stopPrank();
    }
    
    function testOpenShortPosition() public {
        vm.startPrank(user1);
        
        uint256 margin = 1000 * 1e6; // 1000 USDC
        uint256 leverage = 3;
        
        // 授权DEX使用USDC
        usdc.approve(address(dex), margin);
        
        // 开启做空头寸
        dex.openPosition(margin, leverage, false);
        
        // 检查头寸信息
        (uint256 posMargin, uint256 borrowed, int256 position) = dex.positions(user1);
        
        assertEq(posMargin, margin);
        assertEq(borrowed, margin * (leverage - 1)); // 2000 USDC
        assertLt(position, 0); // 应该是负数（做空）
        
        console.log("Position size:", uint256(-position));
        console.log("Borrowed:", borrowed);
        
        vm.stopPrank();
    }
    
    function testClosePosition() public {
        vm.startPrank(user1);
        
        uint256 margin = 1000 * 1e6;
        usdc.approve(address(dex), margin);
        
        // 开启头寸
        dex.openPosition(margin, 5, true);
        
        uint256 balanceBefore = usdc.balanceOf(user1);
        
        // 关闭头寸
        dex.closePosition();
        
        // 检查头寸已关闭
        (, , int256 position) = dex.positions(user1);
        assertEq(position, 0);
        
        // 检查余额变化
        uint256 balanceAfter = usdc.balanceOf(user1);
        console.log("Balance before:", balanceBefore);
        console.log("Balance after:", balanceAfter);
        
        vm.stopPrank();
    }
    
    function testCalculatePnL() public {
        vm.startPrank(user1);
        
        uint256 margin = 1000 * 1e6;
        usdc.approve(address(dex), margin);
        
        // 开启做多头寸
        dex.openPosition(margin, 5, true);
        
        // 计算盈亏
        int256 pnl = dex.calculatePnL(user1);
        console.log("PnL:", pnl >= 0 ? uint256(pnl) : uint256(-pnl));
        console.log("Is Profit:", pnl >= 0);
        
        vm.stopPrank();
    }
    
    function testLiquidation() public {
        // User1开启高杠杆做多头寸
        vm.startPrank(user1);
        uint256 margin = 1000 * 1e6;
        usdc.approve(address(dex), margin);
        dex.openPosition(margin, 10, true); // 10倍杠杆
        vm.stopPrank();
        
        // User2开启大量做空头寸来压低价格
        vm.startPrank(user2);
        for (uint i = 0; i < 3; i++) {
            uint256 shortMargin = 2000 * 1e6;
            usdc.approve(address(dex), shortMargin);
            dex.openPosition(shortMargin, 5, false);
            dex.closePosition();
        }
        vm.stopPrank();
        
        // 检查user1的盈亏
        int256 pnl = dex.calculatePnL(user1);
        console.log("User1 PnL after price drop:", pnl >= 0 ? uint256(pnl) : uint256(-pnl));
        console.log("Is Loss:", pnl < 0);
        
        if (pnl < 0) {
            uint256 loss = uint256(-pnl);
            uint256 liquidationThreshold = (margin * 80) / 100;
            console.log("Loss:", loss);
            console.log("Liquidation threshold:", liquidationThreshold);
            
            if (loss >= liquidationThreshold) {
                // 执行清算
                vm.startPrank(liquidator);
                uint256 liquidatorBalanceBefore = usdc.balanceOf(liquidator);
                
                dex.liquidatePosition(user1);
                
                uint256 liquidatorBalanceAfter = usdc.balanceOf(liquidator);
                console.log("Liquidator reward:", liquidatorBalanceAfter - liquidatorBalanceBefore);
                
                // 检查头寸已被清算
                (, , int256 position) = dex.positions(user1);
                assertEq(position, 0);
                
                vm.stopPrank();
            }
        }
    }
    
    function testCannotOpenMultiplePositions() public {
        vm.startPrank(user1);
        
        uint256 margin = 1000 * 1e6;
        usdc.approve(address(dex), margin * 2);
        
        // 开启第一个头寸
        dex.openPosition(margin, 5, true);
        
        // 尝试开启第二个头寸，应该失败
        vm.expectRevert("Position already open");
        dex.openPosition(margin, 3, false);
        
        vm.stopPrank();
    }
    
    function testVAMMPriceChange() public {
        // 注意：USDC是6位小数，ETH是18位小数
        uint256 initialPrice = (dex.vUSDCAmount() * 1e18) / dex.vETHAmount();
        console.log("Initial price (USDC per ETH):", initialPrice / 1e6); // 除以1e6因为USDC是6位小数
        
        vm.startPrank(user1);
        
        uint256 margin = 5000 * 1e6; // 大额交易
        usdc.approve(address(dex), margin);
        
        // 开启大额做多头寸
        dex.openPosition(margin, 10, true);
        
        uint256 priceAfter = (dex.vUSDCAmount() * 1e18) / dex.vETHAmount();
        console.log("Price after long (USDC per ETH):", priceAfter / 1e6);
        
        // 价格应该上涨
        assertGt(priceAfter, initialPrice);
        
        vm.stopPrank();
    }
}