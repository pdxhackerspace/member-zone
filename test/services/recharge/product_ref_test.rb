require 'test_helper'

module Recharge
  class ProductRefTest < ActiveSupport::TestCase
    test 'reads the 2021-11 ecommerce ids' do
      ids = ProductRef.extract(
        'external_product_id' => { 'ecommerce' => '111' },
        'external_variant_id' => { 'ecommerce' => '222' }
      )

      assert_equal({ external_product_id: '111', external_variant_id: '222' }, ids)
    end

    test 'reads the 2021-01 shopify ids' do
      ids = ProductRef.extract('shopify_product_id' => '333', 'shopify_variant_id' => '444')

      assert_equal({ external_product_id: '333', external_variant_id: '444' }, ids)
    end

    test 'a charge line item uses the same keys' do
      line = {
        'title' => 'Shelf',
        'external_product_id' => { 'ecommerce' => '555' },
        'external_variant_id' => { 'ecommerce' => '666' }
      }

      assert_equal '555', ProductRef.extract(line)[:external_product_id]
      assert_equal '666', ProductRef.extract(line)[:external_variant_id]
    end

    test 'the nested ecommerce id wins when both shapes are present' do
      ids = ProductRef.extract(
        'external_product_id' => { 'ecommerce' => 'nested' },
        'shopify_product_id' => 'scalar'
      )

      assert_equal 'nested', ids[:external_product_id]
    end

    test 'a blank id stays blank' do
      ids = ProductRef.extract('shopify_product_id' => '  ', 'external_variant_id' => { 'ecommerce' => '' })

      assert_nil ids[:external_product_id]
      assert_nil ids[:external_variant_id]
    end
  end
end
