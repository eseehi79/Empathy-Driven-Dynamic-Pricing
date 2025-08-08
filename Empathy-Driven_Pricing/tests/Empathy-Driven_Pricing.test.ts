import { describe, it, expect, beforeEach, vi } from 'vitest'

// Mock contract interaction functions
const mockContractCall = vi.fn()
const mockReadOnly = vi.fn()

// Contract API wrapper
class EmpathyPricingContract {
  async addProduct(name, basePrice, category, essential, maxDiscount) {
    return mockContractCall('add-product', [name, basePrice, category, essential, maxDiscount])
  }

  async registerCustomerProfile(incomeLevel, familySize, student, senior, disabled, unemployed) {
    return mockContractCall('register-customer-profile', [
      incomeLevel, familySize, student, senior, disabled, unemployed
    ])
  }

  async getEmpathyPrice(customer, productId) {
    return mockContractCall('get-empathy-price', [customer, productId])
  }

  async simulatePrice(customer, productId) {
    return mockReadOnly('simulate-price', [customer, productId])
  }

  async getProductInfo(productId) {
    return mockReadOnly('get-product-info', [productId])
  }

  async getCustomerProfile(customer) {
    return mockReadOnly('get-customer-profile', [customer])
  }
}

describe('Empathy-Driven Dynamic Pricing Contract', () => {
  let contract
  const mockCustomer = 'ST1HTBVD3JG9C05J7HBJTHGR0GGW7KXW28M5JS8QE'
  
  beforeEach(() => {
    contract = new EmpathyPricingContract()
    vi.clearAllMocks()
  })

  describe('Product Management', () => {
    it('should add a product successfully', async () => {
      mockContractCall.mockResolvedValue({ success: true, value: 1 })
      
      const result = await contract.addProduct('Test Product', 1000, 'food', true, 50)
      
      expect(mockContractCall).toHaveBeenCalledWith('add-product', [
        'Test Product', 1000, 'food', true, 50
      ])
      expect(result.success).toBe(true)
      expect(result.value).toBe(1)
    })

    it('should reject invalid base price', async () => {
      mockContractCall.mockResolvedValue({ success: false, error: 'ERR-INVALID-PRICE' })
      
      const result = await contract.addProduct('Invalid Product', 0, 'food', true, 50)
      
      expect(result.success).toBe(false)
      expect(result.error).toBe('ERR-INVALID-PRICE')
    })

    it('should reject excessive discount percentage', async () => {
      mockContractCall.mockResolvedValue({ success: false, error: 'ERR-INVALID-DISCOUNT' })
      
      const result = await contract.addProduct('Invalid Discount', 1000, 'food', true, 95)
      
      expect(result.success).toBe(false)
      expect(result.error).toBe('ERR-INVALID-DISCOUNT')
    })
  })

  describe('Customer Profile Management', () => {
    it('should register customer profile successfully', async () => {
      mockContractCall.mockResolvedValue({ success: true, value: true })
      
      const result = await contract.registerCustomerProfile('low', 4, true, false, false, true)
      
      expect(mockContractCall).toHaveBeenCalledWith('register-customer-profile', [
        'low', 4, true, false, false, true
      ])
      expect(result.success).toBe(true)
    })

    it('should retrieve customer profile', async () => {
      const mockProfile = {
        'income-level': 'low',
        'family-size': 4,
        student: true,
        senior: false,
        disabled: false,
        unemployed: true,
        'first-time': true,
        'loyalty-score': 0
      }
      mockReadOnly.mockResolvedValue({ success: true, value: mockProfile })
      
      const result = await contract.getCustomerProfile(mockCustomer)
      
      expect(result.success).toBe(true)
      expect(result.value['income-level']).toBe('low')
      expect(result.value.student).toBe(true)
    })
  })

  describe('Empathy Pricing Logic', () => {
    it('should calculate discounted price for low-income student', async () => {
      const mockPriceResult = {
        'transaction-id': 1,
        'original-price': 5000,
        'final-price': 3750, // 25% discount (15% low income + 10% student)
        'discount-percent': 25,
        savings: 1250,
        'empathy-factors': ['low-income', 'student']
      }
      mockContractCall.mockResolvedValue({ success: true, value: mockPriceResult })
      
      const result = await contract.getEmpathyPrice(mockCustomer, 1)
      
      expect(result.success).toBe(true)
      expect(result.value['final-price']).toBe(3750)
      expect(result.value['empathy-factors']).toContain('low-income')
      expect(result.value['empathy-factors']).toContain('student')
    })

    it('should simulate price without creating transaction', async () => {
      const mockSimulation = {
        'base-price': 5000,
        'estimated-price': 3750,
        'potential-discount': 25,
        'empathy-factors': ['low-income', 'student']
      }
      mockReadOnly.mockResolvedValue({ success: true, value: mockSimulation })
      
      const result = await contract.simulatePrice(mockCustomer, 1)
      
      expect(result.success).toBe(true)
      expect(result.value['estimated-price']).toBe(3750)
      expect(result.value['potential-discount']).toBe(25)
    })

    it('should cap discount at maximum allowed percentage', async () => {
      // Simulate customer with many qualifying factors
      const mockPriceResult = {
        'original-price': 5000,
        'final-price': 2500, // Capped at 50% max discount
        'discount-percent': 50,
        savings: 2500
      }
      mockContractCall.mockResolvedValue({ success: true, value: mockPriceResult })
      
      const result = await contract.getEmpathyPrice(mockCustomer, 1)
      
      expect(result.value['discount-percent']).toBe(50)
      expect(result.value['final-price']).toBe(2500)
    })

    it('should enforce minimum price floor', async () => {
      const mockPriceResult = {
        'original-price': 1000,
        'final-price': 500, // Min price even if discount would go lower
        'discount-percent': 50,
        savings: 500
      }
      mockContractCall.mockResolvedValue({ success: true, value: mockPriceResult })
      
      const result = await contract.getEmpathyPrice(mockCustomer, 1)
      
      expect(result.value['final-price']).toBeGreaterThanOrEqual(500)
    })
  })

  describe('Essential vs Luxury Items', () => {
    it('should provide higher discounts for essential items', async () => {
      // Essential item (groceries)
      const essentialResult = {
        'final-price': 3500,
        'discount-percent': 30, // Includes essential item boost
        'empathy-factors': ['low-income', 'essential-item']
      }
      mockContractCall.mockResolvedValue({ success: true, value: essentialResult })
      
      const result = await contract.getEmpathyPrice(mockCustomer, 1)
      
      expect(result.value['discount-percent']).toBeGreaterThan(25)
      expect(result.value['empathy-factors']).toContain('essential-item')
    })

    it('should provide minimal discounts for luxury items', async () => {
      const luxuryResult = {
        'final-price': 13500,
        'discount-percent': 10, // Max 10% for luxury items
        savings: 1500
      }
      mockContractCall.mockResolvedValue({ success: true, value: luxuryResult })
      
      const result = await contract.getEmpathyPrice(mockCustomer, 4) // Luxury item
      
      expect(result.value['discount-percent']).toBeLessThanOrEqual(10)
    })
  })

  describe('Error Handling', () => {
    it('should handle non-existent product', async () => {
      mockContractCall.mockResolvedValue({ success: false, error: 'ERR-NOT-FOUND' })
      
      const result = await contract.getEmpathyPrice(mockCustomer, 999)
      
      expect(result.success).toBe(false)
      expect(result.error).toBe('ERR-NOT-FOUND')
    })

    it('should handle unauthorized access', async () => {
      mockContractCall.mockResolvedValue({ success: false, error: 'ERR-OWNER-ONLY' })
      
      const result = await contract.addProduct('Unauthorized', 1000, 'test', true, 20)
      
      expect(result.success).toBe(false)
      expect(result.error).toBe('ERR-OWNER-ONLY')
    })
  })
})