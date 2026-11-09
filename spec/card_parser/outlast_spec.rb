# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Outlast" do
  let(:source) do
    Magic::CardGenerator.generate(Magic::CardParser.parse("Test Envoy {2}{W}\nCreature — Human Cleric\nOutlast {W}\n2/3\n"))
  end

  it "becomes a sorcery-speed tap ability that adds a +1/+1 counter" do
    expect(source).to include('costs "{W}, {T}"', "activate_only_as_sorcery", '"+1/+1"')
  end
end
