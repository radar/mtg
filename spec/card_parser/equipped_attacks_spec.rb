# frozen_string_literal: true

require "spec_helper"

RSpec.describe "whenever equipped creature attacks" do
  it "triggers on the attached creature attacking" do
    text = "Test Blade {1}\nArtifact — Equipment\nWhenever equipped creature attacks, each opponent loses 1 life.\nEquip {2}\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include("event.attacker == actor.attached_to")
  end
end
