# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated Umbra armor / Enchant modified creature" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Umbra {1}{W}\nEnchantment — Aura\nEnchant modified creature\nEnchanted creature gets +1/+1.\nUmbra armor\n")
  end

  it "only offers modified creatures" do
    ResolvePermanent("Grizzly Bears")
    expect(Card("Test Umbra", owner: p1).target_choices).to be_empty
  end

  it "defines umbra armor on the Aura" do
    expect(Card("Test Umbra", owner: p1).umbra_armor?(nil, nil)).to eq(true)
  end
end
