# frozen_string_literal: true

require "spec_helper"

RSpec.describe "maximum hand size and skipped draw step rules" do
  def source_for(line)
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Enchantment {2}{B}\nEnchantment\n#{line}\n"))
  end

  it "fixes the maximum hand size" do
    expect(source_for("Your maximum hand size is five.")).to include("def fixed_maximum_hand_size = 5")
  end

  it "skips the draw step" do
    expect(source_for("Skip your draw step.")).to include("def skips_draw_step? = true")
  end
end
